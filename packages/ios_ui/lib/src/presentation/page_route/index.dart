import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 支持侧滑返回、后页视差和全屏模态过渡的页面路由。可直接交给 Navigator.push。
///
/// 全屏对话框从底部进入，不参与侧滑返回。
class IosPageRoute<T>({
  /// 页面正文，路由存活期间保留状态。
  required final WidgetBuilder builder,

  this._title,
  this._maintainState = true,
  this._enablePopGesture = true,
  super.settings,
  super.fullscreenDialog,
  super.requestFocus,
}) extends PageRoute<T> {
  this : super(allowSnapshotting: false);

  final String? _title;
  final bool _maintainState, _enablePopGesture;

  // Navigator.pages 可以用同一个 key 换入新配置，正文与路由行为必须取自同一页。
  IosPage<T>? get _page => settings is IosPage<T> ? settings as IosPage<T> : null;

  /// 未提供标题的导航栏使用这个值。
  String? get title => _page?.title ?? _title;

  /// 是否响应阅读起始边缘的返回手势。仍尊重 PopScope 以及当前导航状态。
  bool get enablePopGesture => _page?.enablePopGesture ?? _enablePopGesture;

  @override
  bool get maintainState => _page?.maintainState ?? _maintainState;
  @override
  bool get fullscreenDialog => _page?.fullscreenDialog ?? super.fullscreenDialog;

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
    // ModalRoute 已逐帧监听前后两页；这里只映射位移，不再为相同进度注册第二组监听。
    final linear = popGestureInProgress;
    final rtl = Directionality.of(context) == .rtl;
    final vertical = fullscreenDialog;
    double progress(double t) => linear ? t : Curves.easeOutCubic.transform(t);
    final incoming = 1 - progress(animation.value);
    final outgoing = progress(secondaryAnimation.value) * .3;
    final body = !linear && MediaQuery.maybeDisableAnimationsOf(context) == true
        ? FadeTransition(opacity: animation, child: child)
        : FractionalTranslation(
            translation: .new((rtl ? -1 : 1) * ((vertical ? 0 : incoming) - outgoing), vertical ? incoming : 0),
            child: Div(
              style: .new(
                bgColor: Div.of(context).bgColor,
                boxShadow: incoming == 0 ? null : const [.new(color: .new(0x30000000), blurRadius: 22)],
              ),
              child: child,
            ),
          );
    if (vertical && !_dragging) return body;
    return LayoutBuilder(
      builder: (context, bounds) {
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
          child: body,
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
        enablePopGesture &&
        !fullscreenDialog &&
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
///
/// 页面变更时保留匹配的 key、名称、业务参数和系统恢复标识。
class const IosPage<T>({
  /// 页面内容。
  required final Widget child,

  /// 导航标题。
  final String? title,

  /// 全屏对话框和离屏保活选项。
  final bool fullscreenDialog = false,
  final bool maintainState = true,

  /// 是否允许页面边缘手势。
  final bool enablePopGesture = true,
  super.key,
  super.name,
  super.arguments,
  super.restorationId,
  super.canPop,
  super.onPopInvoked,
}) extends Page<T> {
  @override
  Route<T> createRoute(BuildContext context) =>
      IosPageRoute<T>(settings: this, builder: (context) => (ModalRoute.settingsOf(context) as IosPage<T>).child);
}
