part of '../../index.dart';

// Android 镜框横向跟手，采样当前文字行；跟随动画由 binding 层统一执行。
ElSelectionMagnifier _buildAndroidMagnifier(
  BuildContext context,
  MagnifierInfo info, {
  required double animationValue,
}) {
  const size = Size(100, 48);
  final center = Offset(info.globalGesturePosition.dx, info.currentLineBoundaries.center.dy - 42);
  return ElSelectionBehavior.createMagnifier(
    context,
    info,
    center: center,
    size: size,
    magnificationScale: 1.25,
    clipBehavior: Clip.hardEdge,
    decoration: MagnifierDecoration(
      opacity: animationValue,
      shape: const StadiumBorder(),
      shadows: const <BoxShadow>[
        BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2)),
        BoxShadow(color: Color(0x1F000000), blurRadius: 1, offset: Offset(0, 1)),
      ],
    ),
    child: const ElView(style: ElStyle(bgColor: Color(0x0EFFFFFF))),
  );
}
