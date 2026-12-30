part of 'index.dart';

/// 动画时钟由 Popup 管理，不为菜单另建控制器。
class _Reveal extends PopupTransition {
  const _Reveal({required this.panelDrawsShadow})
    : super(duration: const .new(milliseconds: 250), reverseDuration: const .new(milliseconds: 300));

  final bool panelDrawsShadow;

  static double _fade(double t) => (1 - math.cos(math.pi * t)) / 2;

  @override
  Widget build(BuildContext context, animation, Widget child) => HookBuilder(
    builder: (context) {
      // 前 100ms 淡入，提前关闭时在最后一次实际展开的位置淡出。
      final opened = useRef(0.0);
      if (animation.isForwardOrCompleted) opened.value = animation.value;
      final t = opened.value;
      // 展开完毕后数据菜单使用面板自身的圆角和投影，外层不再裁剪或叠加第二层阴影。
      final revealed = panelDrawsShadow && t == 1;
      final alpha = _fade((t / .4).clamp(0.0, 1.0));
      final opacity = t == 0 ? 0.0 : alpha * _fade((animation.value / t).clamp(0.0, 1.0));
      final geometry = Popup.watch(context)?.geometry;
      final start = geometry == null ? Rect.zero : geometry.anchorRect.shift(-geometry.panelRect.topLeft);
      final end = Offset.zero & (geometry?.panelRect.size ?? Size.zero);
      final x = const Cubic(0, 0, .2, 1).transform(t);
      final y = Curves.fastOutSlowIn.transform(t);
      final clip = Rect.fromLTRB(
        start.left * (1 - x),
        start.top * (1 - y),
        start.right + (end.right - start.right) * x,
        start.bottom + (end.bottom - start.bottom) * y,
      );
      // 测量前后保持同一棵内容子树，移动正文而非缩放文字。阴影放在裁剪区域外。
      return Div(
        style: .new(opacity: opacity),
        child: Stack(
          clipBehavior: .none,
          fit: .passthrough,
          children: [
            Positioned.fromRect(
              rect: clip,
              child: IgnorePointer(
                child: Div(
                  style: .new(
                    borderRadius: .circular(4),
                    boxShadow: revealed ? null : AndroidShadow.scale(AndroidShadow.menu, y),
                  ),
                ),
              ),
            ),
            Div(
              style: revealed
                  ? null
                  : .new(clipBehavior: .antiAlias, clipPath: _SurfaceClipper(geometry == null ? null : clip)),
              child: Div(
                style: .new(transform: .translate(clip.center.dx - end.center.dx, clip.center.dy - end.center.dy)),
                child: child,
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _SurfaceClipper extends CustomClipper<Path> {
  const _SurfaceClipper(this.rect);

  final Rect? rect;

  @override
  Path getClip(Size size) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect ?? (Offset.zero & size), const .circular(4)));

  @override
  bool shouldReclip(_SurfaceClipper oldClipper) => rect != oldClipper.rect;
}
