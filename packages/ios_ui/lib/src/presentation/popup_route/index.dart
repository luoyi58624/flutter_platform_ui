import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show KeyRepeatEvent, LogicalKeyboardKey;

import '../../app/index.dart';

/// 居中的自定义弹窗路由。可直接 push 或通过 [show] 保留发起位置的主题与阅读方向。
///
/// 只提供路由行为和尺寸约束，不强制绘制背景。通常搭配 CupertinoAlertDialog 或 CupertinoPopupSurface。
class CupertinoDialogRoute<T> extends _PopupRoute<T> {
  /// 默认必须通过内容操作显式退出。使用 [settings] 可为路由设置名称。
  CupertinoDialogRoute({
    required super.builder,
    super.barrierDismissible = false,
    super.barrierLabel = '关闭对话框',
    super.barrierColor,
    super.insetPadding = const .all(16),
    super.maxWidth = 300,
    super.settings,
    super.requestFocus,
    super.reduceMotion,
    super.themes,
    super.textDirection,
  }) : super(bottom: false);

  /// 通过 Navigator.pop 返回任意类型的值。用户取消时返回 null。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool dismissible = false,
    bool useRootNavigator = false,
    String barrierLabel = '关闭对话框',
    Color barrierColor = const .new(0x66000000),
    EdgeInsetsGeometry insetPadding = const .all(16),
    double? maxWidth,
    bool? requestFocus,
    RouteSettings? settings,
  }) {
    final nav = Navigator.of(context, rootNavigator: useRootNavigator);
    final modern = CupertinoComponents.of(context).version == .ios26;
    return nav.push<T>(
      CupertinoDialogRoute<T>(
        builder: builder,
        barrierDismissible: dismissible,
        barrierLabel: barrierLabel,
        barrierColor: barrierColor,
        insetPadding: insetPadding,
        maxWidth: maxWidth ?? (modern ? 300 : 270),
        requestFocus: requestFocus,
        settings: settings,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
        themes: InheritedTheme.capture(from: context, to: nav.context),
        textDirection: Directionality.of(context),
      ),
    );
  }
}

/// 从底部滑入的轻量模态内容。与 CupertinoSheetRoute 不同，不缩小上一页，也不接管子控件拖动。
class CupertinoModalPopupRoute<T> extends _PopupRoute<T> {
  /// 宽屏居中并限制宽度。底部自动避开安全区和键盘。
  CupertinoModalPopupRoute({
    required super.builder,
    super.barrierDismissible = true,
    super.barrierLabel = '关闭面板',
    super.barrierColor,
    super.insetPadding = .zero,
    super.maxWidth = 540,
    super.settings,
    super.requestFocus,
    super.reduceMotion,
    super.themes,
    super.textDirection,
  }) : super(bottom: true);

  /// 适合临时操作、选择面板或媒体控制。默认点击背景或系统返回时以 null 退出。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool dismissible = true,
    bool useRootNavigator = false,
    String barrierLabel = '关闭面板',
    Color barrierColor = const .new(0x66000000),
    EdgeInsetsGeometry insetPadding = .zero,
    double maxWidth = 540,
    bool? requestFocus,
    RouteSettings? settings,
  }) {
    final nav = Navigator.of(context, rootNavigator: useRootNavigator);
    return nav.push<T>(
      CupertinoModalPopupRoute<T>(
        builder: builder,
        barrierDismissible: dismissible,
        barrierLabel: barrierLabel,
        barrierColor: barrierColor,
        insetPadding: insetPadding,
        maxWidth: maxWidth,
        requestFocus: requestFocus,
        settings: settings,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
        themes: InheritedTheme.capture(from: context, to: nav.context),
        textDirection: Directionality.of(context),
      ),
    );
  }
}

/// 自定义路由共享遮罩、焦点环、键盘避让和 PopScope；动画只作用在自然高度的内容上。
abstract class _PopupRoute<T> extends PopupRoute<T> {
  _PopupRoute({
    required this.builder,
    required this._bottom,
    required this.barrierDismissible,
    required this.barrierLabel,
    required this.insetPadding,
    required this.maxWidth,
    this.barrierColor = const .new(0x66000000),
    this.reduceMotion = false,
    this.textDirection,
    this.themes,
    super.settings,
    super.requestFocus,
  }) : assert(maxWidth > 0),
       super(traversalEdgeBehavior: .closedLoop);

  final bool _bottom;

  /// 由当前路由上下文构建内容，内部有独立焦点范围。
  final WidgetBuilder builder;

  /// 最小边距和最大宽度。实际宽度仍受可用空间限制。
  final EdgeInsetsGeometry insetPadding;
  final double maxWidth;

  /// 不播放入场和退场动画。
  final bool reduceMotion;

  /// 通过 show 打开时自动带入触发位置的主题和排版方向。
  final CapturedThemes? themes;
  final TextDirection? textDirection;

  @override
  final bool barrierDismissible;
  @override
  final String barrierLabel;
  @override
  final Color barrierColor;
  @override
  Duration get transitionDuration => reduceMotion ? .zero : .new(milliseconds: _bottom ? 310 : 220);
  @override
  Duration get reverseTransitionDuration => reduceMotion ? .zero : const .new(milliseconds: 200);

  @override
  Widget buildModalBarrier() => AnimatedBuilder(
    animation: animation!,
    builder: (_, _) => ModalBarrier(
      color: barrierColor.withValues(alpha: barrierColor.a * Curves.easeOut.transform(animation!.value)),
      dismissible: barrierDismissible,
      semanticsLabel: barrierLabel,
      onDismiss: () {
        // 让子树的退出检查先运行。反向动画期间不弹出下方的页面。
        if (isCurrent && barrierDismissible) navigator?.maybePop();
      },
    ),
  );

  @override
  Widget buildPage(BuildContext context, animation, secondaryAnimation) {
    final direction = textDirection ?? Directionality.of(context);
    final page = Directionality(
      textDirection: direction,
      child: PopScope<T>(
        canPop: barrierDismissible,
        child: Div(
          semantics: const .new(explicitChildNodes: true, properties: .new(scopesRoute: true)),
          child: MediaQuery.removeViewInsets(
            context: context,
            removeBottom: true,
            removeTop: true,
            removeLeft: true,
            removeRight: true,
            child: SafeArea(
              child: Padding(
                padding: MediaQuery.viewInsetsOf(context) + insetPadding.resolve(direction),
                child: Div(
                  style: .new(alignment: _bottom ? .bottomCenter : .center),
                  child: Builder(builder: _panel),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return themes?.wrap(page) ?? page;
  }

  Widget _panel(BuildContext context) {
    final panel = Div(
      style: .new(maxWidth: maxWidth, bgColor: const .new(0x00000000)),
      child: FocusScope(
        autofocus: requestFocus,
        includeSemantics: false,
        onKeyEvent: (_, event) =>
            event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.escape ? .handled : .ignored,
        child: KeepFocusScope(child: Builder(builder: builder)),
      ),
    );
    if (reduceMotion || MediaQuery.disableAnimationsOf(context)) return panel;
    final progress = animation!.drive(CurveTween(curve: Curves.easeOutCubic));
    if (_bottom) {
      return SlideTransition(
        position: progress.drive(Tween<Offset>(begin: const .new(0, 1), end: .zero)),
        child: panel,
      );
    }
    final modern = CupertinoComponents.of(context).version == .ios26;
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween<double>(begin: modern ? .88 : 1.08, end: 1)),
        child: panel,
      ),
    );
  }
}
