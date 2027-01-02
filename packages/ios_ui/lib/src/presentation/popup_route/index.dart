import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show KeyRepeatEvent;

import '../../components/skin/index.dart';

/// 居中的自定义弹窗路由。可直接 push 或通过 [show] 保留发起位置的主题与阅读方向。
///
/// 只提供路由行为和尺寸约束，不强制绘制背景。通常搭配 IosAlertDialog 或 IosPopupSurface。
/// 默认必须通过内容操作显式退出。使用 [settings] 可为路由设置名称。
class IosDialogRoute<T>({
  required super.builder,
  super.barrierDismissible = false,
  super.barrierLabel = '关闭对话框',
  super.barrierColor,
  super.insetPadding = const .all(16),
  super.maxWidth = 300,
  super.settings,
  super.requestFocus,
}) extends _PopupRoute<T> {
  this : super(bottom: false);

  /// 使用当前预设的对话框宽度，取消时返回 null。自定宽度、遮罩或初始焦点时直接 push 路由。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool dismissible = false,
    bool useRootNavigator = false,
    String barrierLabel = '关闭对话框',
    EdgeInsetsGeometry insetPadding = const .all(16),
    RouteSettings? settings,
  }) => IosDialogRoute<T>(
    builder: builder,
    barrierDismissible: dismissible,
    barrierLabel: barrierLabel,
    insetPadding: insetPadding,
    maxWidth: ControlSkin.of(context).dialogWidth,
    settings: settings,
  )._push(context, useRootNavigator);
}

/// 从底部滑入的轻量模态内容。与 IosSheetRoute 不同，不缩小上一页，也不接管子控件拖动。
/// 宽屏居中并限制宽度。底部自动避开安全区和键盘。
class IosModalPopupRoute<T>({
  required super.builder,
  super.barrierDismissible = true,
  super.barrierLabel = '关闭面板',
  super.barrierColor,
  super.insetPadding = .zero,
  super.maxWidth = 540,
  super.settings,
  super.requestFocus,
}) extends _PopupRoute<T> {
  this : super(bottom: true);

  /// 默认点击背景或系统返回时以 null 退出。自定宽度、遮罩或初始焦点时直接 push 路由。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool dismissible = true,
    bool useRootNavigator = false,
    String barrierLabel = '关闭面板',
    EdgeInsetsGeometry insetPadding = .zero,
    RouteSettings? settings,
  }) => IosModalPopupRoute<T>(
    builder: builder,
    barrierDismissible: dismissible,
    barrierLabel: barrierLabel,
    insetPadding: insetPadding,
    settings: settings,
  )._push(context, useRootNavigator);
}

/// 自定义路由共享遮罩、焦点环、键盘避让和 PopScope；动画只作用在自然高度的内容上。
abstract class _PopupRoute<T>({
  /// 由当前路由上下文构建内容，内部有独立焦点范围。
  required final WidgetBuilder builder,
  required final bool _bottom,
  @override required final bool barrierDismissible,
  @override required final String barrierLabel,

  /// 最小边距和最大宽度。实际宽度仍受可用空间限制。
  required final EdgeInsetsGeometry insetPadding,
  required final double maxWidth,
  @override final Color barrierColor = const .new(0x66000000),
  super.settings,
  super.requestFocus,
}) extends PopupRoute<T> {
  this : assert(maxWidth > 0), super(traversalEdgeBehavior: .closedLoop);

  CapturedThemes? _themes;
  TextDirection? _direction;
  bool? _capturedMotion;
  bool get _reduceMotion =>
      _capturedMotion ??
      navigator?.context.getInheritedWidgetOfExactType<MediaQuery>()?.data.disableAnimations ??
      false;

  /// show 只在发起处捕获一次环境；直接 push 的路由继承导航器环境。
  Future<T?> _push(BuildContext context, bool root) {
    final navigator = Navigator.of(context, rootNavigator: root);
    _themes = InheritedTheme.capture(from: context, to: navigator.context);
    _direction = Directionality.of(context);
    _capturedMotion = MediaQuery.disableAnimationsOf(context);
    return navigator.push<T>(this);
  }

  @override
  Duration get transitionDuration => _reduceMotion ? .zero : .new(milliseconds: _bottom ? 310 : 220);
  @override
  Duration get reverseTransitionDuration => _reduceMotion ? .zero : const .new(milliseconds: 200);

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
    final direction = _direction ?? Directionality.of(context);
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
              child: Div(
                style: .new(
                  padding: MediaQuery.viewInsetsOf(context) + insetPadding.resolve(direction),
                  alignment: _bottom ? .bottomCenter : .center,
                ),
                child: Builder(builder: _panel),
              ),
            ),
          ),
        ),
      ),
    );
    return _themes?.wrap(page) ?? page;
  }

  Widget _panel(BuildContext context) {
    final panel = Div(
      style: .new(maxWidth: maxWidth, bgColor: const .new(0x00000000)),
      child: FocusScope(
        autofocus: requestFocus,
        includeSemantics: false,
        onKeyEvent: (_, event) => event is KeyRepeatEvent && event.logicalKey == .escape ? .handled : .ignored,
        child: KeepFocusScope(child: Builder(builder: builder)),
      ),
    );
    if (_reduceMotion || MediaQuery.disableAnimationsOf(context)) return panel;
    final progress = animation!.drive(CurveTween(curve: Curves.easeOutCubic));
    if (_bottom) {
      return SlideTransition(
        position: progress.drive(Tween<Offset>(begin: const .new(0, 1), end: .zero)),
        child: panel,
      );
    }
    final skin = ControlSkin.of(context);
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween<double>(begin: skin.dialogScale, end: 1)),
        child: panel,
      ),
    );
  }
}
