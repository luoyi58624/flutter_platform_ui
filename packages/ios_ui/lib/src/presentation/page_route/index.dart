import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/animation.dart' as flutter show Animation;

/// 支持侧滑返回、后页视差和全屏模态过渡的页面路由。可直接交给 Navigator.push。
class CupertinoPageRoute<T> extends PageRoute<T> {
  /// 全屏对话框从底部进入，不参与侧滑返回。
  CupertinoPageRoute({
    required this.builder,
    this.title,
    this.maintainState = true,
    this.enablePopGesture = true,
    super.settings,
    super.fullscreenDialog,
    super.requestFocus,
    super.allowSnapshotting = false,
  });

  /// 页面正文，路由存活期间保留状态。
  final WidgetBuilder builder;

  /// 页面标题。未指定 middle 的导航栏会使用这个值。
  final String? title;

  /// 是否响应阅读起始边缘的返回手势。仍尊重 PopScope 以及当前导航状态。
  final bool enablePopGesture;

  @override
  final bool maintainState;

  @override
  Duration get transitionDuration => const .new(milliseconds: 390);

  @override
  Duration get reverseTransitionDuration => const .new(milliseconds: 320);

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get popGestureEnabled =>
      enablePopGesture &&
      isCurrent &&
      !popGestureInProgress &&
      secondaryAnimation!.isDismissed &&
      super.popGestureEnabled;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is PageRoute && (!nextRoute.fullscreenDialog || nextRoute.delegatedTransition != null);

  @override
  Widget buildPage(BuildContext context, animation, secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, animation, secondaryAnimation, Widget child) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (fullscreenDialog) {
      return CupertinoFullscreenDialogTransition(
        primaryRouteAnimation: animation,
        secondaryRouteAnimation: secondaryAnimation,
        linearTransition: popGestureInProgress,
        reduceMotion: reduce,
        child: child,
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final rtl = Directionality.of(context) == .rtl;
        final safe = MediaQuery.paddingOf(context);
        final edge = math.max(24.0, rtl ? safe.right : safe.left);
        final width = bounds.maxWidth;
        double distance(double x) => rtl ? width - x : x;
        return Div(
          event: .new(
            behavior: .opaque,
            config: .touchDrag,
            onDragDown: (event) {
              if (_dragging || !popGestureEnabled) return;
              final x = distance(event.localX);
              _start = x <= edge ? x : null;
            },
            onHorizontalDragStart: (event) {
              if (_start == null ||
                  !popGestureEnabled ||
                  width <= 0 ||
                  event.dragDirection != (rtl ? AxisDirection.left : AxisDirection.right)) {
                _start = null;
                return;
              }
              _dragging = true;
              event.eagerGesture(cancelSelfTap: true);
              navigator!.didStartUserGesture();
              _update(distance(event.localX), width);
            },
            onHorizontalDragUpdate: (event) {
              if (!_dragging) return;
              event.eagerGesture(cancelSelfTap: true);
              _update(distance(event.localX), width);
            },
            onHorizontalDragEnd: (event) => _end((event.primaryVelocity ?? 0) * (rtl ? -1 : 1), width),
            onHorizontalDragCancel: (_) => _end(0, width, cancel: true),
          ),
          child: CupertinoPageTransition(
            primaryRouteAnimation: animation,
            secondaryRouteAnimation: secondaryAnimation,
            linearTransition: popGestureInProgress,
            reduceMotion: reduce,
            child: child,
          ),
        );
      },
    );
  }

  double? _start;
  bool _dragging = false;

  /// 保留一个很小的非零进度，避免指针拖至另一边后尚未松手就触发路由销毁。
  void _update(double x, double width) {
    if (isCurrent && _dragging) controller!.value = (1 - (x - _start!) / width).clamp(.0001, 1.0);
  }

  /// 结束手势前再次检查当前路由。快速反向甩动优先于过半的距离。
  void _end(double velocity, double width, {bool cancel = false}) {
    _start = null;
    if (!_dragging) return;
    _dragging = false;
    final nav = navigator!;
    final transition = controller!;
    if (!isCurrent || !nav.mounted) {
      _stop(nav);
      return;
    }
    final close =
        !cancel &&
        popDisposition == .pop &&
        !willHandlePopInternally &&
        (velocity.abs() > width ? velocity > 0 : transition.value < .5);
    if (close) nav.pop();
    final remaining = close ? transition.value : 1 - transition.value;
    final duration = Duration(milliseconds: (80 + remaining * 225).round());
    final ticker = close
        ? transition.animateBack(0, duration: duration, curve: Curves.easeOutCubic)
        : transition.animateTo(1, duration: duration, curve: Curves.easeOutCubic);
    ticker.whenCompleteOrCancel(() => _stop(nav));
  }

  void _stop(NavigatorState nav) {
    if (nav.mounted && nav.userGestureInProgress) nav.didStopUserGesture();
  }

  @override
  void dispose() {
    final nav = navigator;
    if (_dragging && nav != null) {
      _dragging = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _stop(nav));
    }
    super.dispose();
  }
}

/// 声明式 Navigator.pages 使用的 iOS 页面。更新同键页面时从最新的 settings 取正文。
class CupertinoPage<T> extends Page<T> {
  /// 页面变更时保留匹配的 key、名称、业务参数和系统恢复标识。
  const CupertinoPage({
    required this.child,
    this.title,
    this.fullscreenDialog = false,
    this.maintainState = true,
    this.enablePopGesture = true,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  /// 页面内容。
  final Widget child;

  /// 导航标题。
  final String? title;

  /// 全屏对话框和离屏保活选项。
  final bool fullscreenDialog, maintainState;

  /// 是否允许页面边缘手势。
  final bool enablePopGesture;

  @override
  Route<T> createRoute(BuildContext context) => CupertinoPageRoute<T>(
    settings: this,
    title: title,
    fullscreenDialog: fullscreenDialog,
    maintainState: maintainState,
    enablePopGesture: enablePopGesture,
    builder: (context) => (ModalRoute.settingsOf(context) as CupertinoPage<T>).child,
  );
}

/// 新页从阅读结束侧滑入，旧页以较小位移退到后方。交互返回时可直接跟随手指。
class CupertinoPageTransition extends StatelessWidget {
  /// 分别传入当前路由和下一层路由的动画。
  const CupertinoPageTransition({
    super.key,
    required this.primaryRouteAnimation,
    required this.secondaryRouteAnimation,
    required this.child,
    this.linearTransition = false,
    this.reduceMotion = false,
  });

  /// 入场和被下一页覆盖的进度。
  final flutter.Animation<double> primaryRouteAnimation, secondaryRouteAnimation;

  /// 手势接管时使用线性映射，减少动态效果时改为淡入淡出。
  final bool linearTransition, reduceMotion;

  /// 被移动的页面。
  final Widget child;

  bool get _vertical => false;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion && !linearTransition) return FadeTransition(opacity: primaryRouteAnimation, child: child);
    final sign = Directionality.of(context) == .rtl ? -1.0 : 1.0;
    double progress(double t) => linearTransition ? t : Curves.easeOutCubic.transform(t);
    return AnimatedBuilder(
      animation: Listenable.merge([primaryRouteAnimation, secondaryRouteAnimation]),
      child: child,
      builder: (context, page) {
        final incoming = 1 - progress(primaryRouteAnimation.value);
        final outgoing = progress(secondaryRouteAnimation.value) * .3;
        return FractionalTranslation(
          translation: .new(sign * ((_vertical ? 0 : incoming) - outgoing), _vertical ? incoming : 0),
          child: Div(
            style: .new(
              bgColor: Div.of(context).bgColor,
              boxShadow: incoming == 0 ? null : const [.new(color: .new(0x30000000), blurRadius: 22)],
            ),
            child: page,
          ),
        );
      },
    );
  }
}

/// 从下方推入、不把后页横向推开的全屏表单过渡。
class CupertinoFullscreenDialogTransition extends CupertinoPageTransition {
  /// 配合 fullscreenDialog 路由使用；需要保留后页边缘时改用 CupertinoSheet。
  const CupertinoFullscreenDialogTransition({
    super.key,
    required super.primaryRouteAnimation,
    required super.secondaryRouteAnimation,
    required super.child,
    super.linearTransition,
    super.reduceMotion,
  });

  @override
  bool get _vertical => true;
}
