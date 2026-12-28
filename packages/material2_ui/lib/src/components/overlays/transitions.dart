import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' hide Animation;
import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

/// Material 菜单动画，仅在成品层选择平台预设。
abstract final class MaterialMenuTransitions {
  /// 指针位置弹出的面板。
  static PopupTransition get contextMenu =>
      defaultTargetPlatform.isDesktop ? const _DesktopContextMenuTransition() : const _MobileContextMenuTransition();

  /// 按钮锚定的菜单。
  static const popupMenu = _PopupMenuTransition();

  /// 面板在屏幕边缘翻转后，仍从靠近指针的角展开。
  static Widget _frame(BuildContext context, Widget child, {required double scale, required double opacity}) => Div(
    style: Style(
      opacity: opacity,
      transform: Transform.scale(scale),
      transformOrigin:
          Popup.watch(context)?.geometry?.origin ?? AlignmentDirectional.topStart.resolve(Directionality.of(context)),
    ),
    child: child,
  );
}

/// 桌面端轻微放大并淡入，关闭时立即移除面板。
class _DesktopContextMenuTransition extends PopupTransition {
  const _DesktopContextMenuTransition()
    : super(duration: const Duration(milliseconds: 130), reverseDuration: Duration.zero);

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final progress = Curves.easeOut.transform(animation.value);
    return MaterialMenuTransitions._frame(context, child, scale: .97 + .03 * progress, opacity: progress);
  }
}

/// 移动端 190ms 完成淡入，260ms 完成缩放；退场只淡出。
class _MobileContextMenuTransition extends PopupTransition {
  const _MobileContextMenuTransition()
    : super(duration: const Duration(milliseconds: 260), reverseDuration: const Duration(milliseconds: 200));

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) =>
      _MobileContextMenuFrame(animation, child);
}

class _MobileContextMenuFrame extends StatefulWidget {
  const _MobileContextMenuFrame(this.animation, this.child);

  final Animation<double> animation;
  final Widget child;

  @override
  State<_MobileContextMenuFrame> createState() => _MobileContextMenuFrameState();
}

class _MobileContextMenuFrameState extends State<_MobileContextMenuFrame> {
  static const _scale = Cubic(.18, .79, .22, 1);
  static const _opacity = Interval(0, 190 / 260, curve: Curves.ease);

  // 每个面板保留最后一帧进场进度，中途关闭时保持当前尺寸。
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    final animation = widget.animation;
    if (animation.isForwardOrCompleted) _progress = animation.value;
    final fade = _progress == 0 ? 0.0 : Curves.ease.transform((animation.value / _progress).clamp(0.0, 1.0));
    return MaterialMenuTransitions._frame(
      context,
      widget.child,
      scale: _scale.transform(_progress),
      opacity: _opacity.transform(_progress) * fade,
    );
  }
}

/// 进场先展开外壳再显示内容，执行命令后在原处快速淡出。
class _PopupMenuTransition extends PopupTransition {
  const _PopupMenuTransition()
    : super(duration: const .new(milliseconds: 300), reverseDuration: const .new(milliseconds: 125));

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) => _PopupMenuFrame(animation, child);

  @override
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) => FadeTransition(
    opacity: AlwaysStoppedAnimation(Curves.easeInSine.transform(animation.value)),
    alwaysIncludeSemantics: true,
    child: child,
  );
}

class _PopupMenuFrame extends StatefulWidget {
  const _PopupMenuFrame(this.animation, this.child);

  final Animation<double> animation;
  final Widget child;

  @override
  State<_PopupMenuFrame> createState() => _PopupMenuFrameState();
}

class _PopupMenuFrameState extends State<_PopupMenuFrame> {
  // 每个面板独立记录进场进度，提前关闭时从最后一帧淡出，不缩回。
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    final animation = widget.animation;
    if (animation.isForwardOrCompleted) _progress = animation.value;
    final progress = Curves.decelerate.transform(_progress);
    final fade = _progress == 0 ? 0.0 : Curves.easeIn.transform((animation.value / _progress).clamp(0.0, 1.0));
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
      style: Style(
        opacity: progress * fade,
        transform: Transform.scale(.2 + .8 * progress),
        transformOrigin: alignment,
      ),
      child: widget.child,
    );
  }
}
