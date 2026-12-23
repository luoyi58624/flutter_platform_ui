import 'package:flutter/widgets.dart';

import '../../../cores/popup/index.dart' show ElPopup;
import '../../../cores/popup/transition/index.dart' show ElPopupTransition;

/// 从指针落点展开，190ms 完成淡入，260ms 完成缩放；退场只淡出。
class MobileContextMenuTransition extends ElPopupTransition {
  const MobileContextMenuTransition()
    : super(
        duration: const Duration(milliseconds: 260),
        reverseDuration: const Duration(milliseconds: 200),
      );

  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) => _MobileContextMenuFrame(animation, child);
}

class _MobileContextMenuFrame extends StatefulWidget {
  const _MobileContextMenuFrame(this.animation, this.child);

  final Animation<double> animation;
  final Widget child;

  @override
  State<_MobileContextMenuFrame> createState() =>
      _MobileContextMenuFrameState();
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
    final fade = _progress == 0
        ? 0.0
        : Curves.ease.transform((animation.value / _progress).clamp(0.0, 1.0));
    return Opacity(
      opacity: _opacity.transform(_progress) * fade,
      child: Transform.scale(
        scale: _scale.transform(_progress),
        alignment:
            ElPopup.watch(context)?.geometry?.origin ??
            AlignmentDirectional.topStart.resolve(Directionality.of(context)),
        child: widget.child,
      ),
    );
  }
}
