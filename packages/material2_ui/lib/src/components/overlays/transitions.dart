import 'package:material2_ui/src/core.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookBuilder, useRef;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

/// Material 菜单动画，仅在成品层选择平台预设。
abstract final class MaterialMenuTransitions {
  /// 指针位置弹出的面板。
  static PopupTransition get contextMenu =>
      defaultTargetPlatform.isDesktop ? const _DesktopContextMenuTransition() : const _MenuTransition.mobile();

  /// 按钮锚定的菜单。
  static const popupMenu = _MenuTransition.popup();

  /// 面板在屏幕边缘翻转后，仍从靠近指针的角展开。
  static Widget _frame(BuildContext context, Widget child, {required double scale, required double opacity}) => Div(
    style: .new(
      opacity: opacity,
      transform: .scale(scale),
      transformOrigin:
          Popup.watch(context)?.geometry?.origin ?? AlignmentDirectional.topStart.resolve(Directionality.of(context)),
    ),
    child: child,
  );
}

/// 桌面端轻微放大并淡入，关闭时立即移除面板。
class _DesktopContextMenuTransition extends PopupTransition {
  const _DesktopContextMenuTransition()
    : super(duration: const .new(milliseconds: 130), reverseDuration: Duration.zero);

  @override
  Widget build(BuildContext context, animation, Widget child) {
    final progress = Curves.easeOut.transform(animation.value);
    return MaterialMenuTransitions._frame(context, child, scale: .97 + .03 * progress, opacity: progress);
  }
}

/// 触屏右键菜单与锚定菜单都保持最后一帧的尺寸退场。动画进度由每个 Popup 单独持有。
class _MenuTransition extends PopupTransition {
  const _MenuTransition.mobile()
    : anchored = false,
      super(duration: const .new(milliseconds: 260), reverseDuration: const .new(milliseconds: 200));

  const _MenuTransition.popup()
    : anchored = true,
      super(duration: const .new(milliseconds: 300), reverseDuration: const .new(milliseconds: 125));

  final bool anchored;

  @override
  Widget build(BuildContext context, animation, Widget child) => HookBuilder(
    builder: (context) {
      final opened = useRef(0.0);
      if (animation.isForwardOrCompleted) opened.value = animation.value;
      final t = opened.value;
      final ratio = t == 0 ? 0.0 : (animation.value / t).clamp(0.0, 1.0);
      if (!anchored) {
        return MaterialMenuTransitions._frame(
          context,
          child,
          scale: const Cubic(.18, .79, .22, 1).transform(t),
          opacity: const Interval(0, 190 / 260, curve: Curves.ease).transform(t) * Curves.ease.transform(ratio),
        );
      }
      final progress = Curves.decelerate.transform(t);
      // 主轴固定在靠近目标的边，交叉轴使用边界避让后的实际落点。
      final geometry = Popup.watch(context)?.geometry;
      final origin = geometry?.origin ?? Alignment.center;
      final alignment = switch (geometry?.direction) {
        .up => Alignment(origin.x, 1),
        .down => Alignment(origin.x, -1),
        .left => Alignment(1, origin.y),
        .right => Alignment(-1, origin.y),
        null => origin,
      };
      return Div(
        style: .new(
          opacity: progress * Curves.easeIn.transform(ratio),
          transform: .scale(.2 + .8 * progress),
          transformOrigin: alignment,
        ),
        child: child,
      );
    },
  );

  /// 只有锚定菜单的内容比外壳稍晚显现。
  @override
  Widget buildContent(BuildContext context, animation, Widget child) => !anchored
      ? child
      : FadeTransition(
          opacity: AlwaysStoppedAnimation(Curves.easeInSine.transform(animation.value)),
          alwaysIncludeSemantics: true,
          child: child,
        );
}
