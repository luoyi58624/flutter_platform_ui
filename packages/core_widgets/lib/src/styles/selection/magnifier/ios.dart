part of 'index.dart';

/// iOS 的蓝色描边镜框，按原始比例显示采样区域。
RawMagnifier buildIosMagnifier(
  BuildContext context, {
  required Size size,
  required Offset focalPointOffset,
  required double opacity,
}) {
  return RawMagnifier(
    size: size,
    focalPointOffset: focalPointOffset,
    decoration: MagnifierDecoration(
      opacity: opacity,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.elliptical(60, 50)),
        side: flutter.BorderSide(color: Color(0xFF007AFF), width: 2),
      ),
      shadows: const [
        flutter.BoxShadow(
          color: Color.fromARGB(25, 0, 0, 0),
          blurRadius: 11,
          spreadRadius: 0.2,
          blurStyle: BlurStyle.outer,
        ),
      ],
    ),
  );
}
