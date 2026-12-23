part of 'index.dart';

class _Slide extends ElPopupTransition {
  const _Slide({
    super.duration = const Duration(milliseconds: 180),
    super.reverseDuration,
    this.distance = 12,
    this.curve = Curves.easeOut,
  }) : assert(distance >= 0 && distance < double.infinity);

  final double distance;
  final Curve curve;

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final direction = ElPopup.watch(context)?.geometry?.direction ?? AxisDirection.down;
    final t = curve.transform(animation.value);
    final d = (1 - t) * distance;
    final offset = switch (direction) {
      AxisDirection.down => Offset(0, -d),
      AxisDirection.up => Offset(0, d),
      AxisDirection.left => Offset(d, 0),
      AxisDirection.right => Offset(-d, 0),
    };
    // 指针弹窗第一帧就已接管命中，淡入只改变绘制。
    return FadeTransition(
      opacity: AlwaysStoppedAnimation(t.clamp(0.0, 1.0)),
      child: ElView(
        style: ElStyle(transform: ElTransform.translate(offset.dx, offset.dy)),
        child: child,
      ),
    );
  }
}
