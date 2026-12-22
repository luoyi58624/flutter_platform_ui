part of '../../index.dart';

// iOS 保留旧版的行带显隐、轻微跟手位移和镜框入场行程。
ElSelectionMagnifier? _buildIosMagnifier(BuildContext context, MagnifierInfo info, {required double animationValue}) {
  final lineCenter = info.caretRect.center.dy;
  if (lineCenter - info.globalGesturePosition.dy < -48) return null;
  const size = Size(80, 47.5);
  final progress = animationValue.clamp(0.0, 1.0);
  final verticalPosition = math.max(lineCenter, lineCenter - (lineCenter - info.globalGesturePosition.dy) / 10);
  final center = Offset(info.globalGesturePosition.dx, verticalPosition - 49.75 + 26 * (1 - progress));
  final borderColor = DefaultSelectionStyle.of(context).cursorColor ?? const Color(0xFF007AFF);
  return ElSelectionBehavior.createMagnifier(
    context,
    info,
    center: center,
    horizontalMargin: 10,
    focalPoint: (rect) => Offset(rect.center.dx, lineCenter),
    size: size,
    magnificationScale: 1,
    decoration: MagnifierDecoration(
      opacity: progress,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.elliptical(60, 50)),
        side: BorderSide(color: borderColor, width: 2),
      ),
      shadows: const <BoxShadow>[
        BoxShadow(color: Color.fromARGB(25, 0, 0, 0), blurRadius: 11, spreadRadius: 0.2, blurStyle: BlurStyle.outer),
      ],
    ),
  );
}
