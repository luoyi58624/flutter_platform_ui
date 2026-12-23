part of 'index.dart';

/// Android 和 Fuchsia 共用的胶囊形放大镜。
class AndroidMagnifierStyle extends MagnifierStyle {
  const AndroidMagnifierStyle();

  @override
  Size get size => const Size(100, 48);

  @override
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity}) {
    return RawMagnifier(
      size: size,
      focalPointOffset: focalPointOffset,
      magnificationScale: 1.25,
      clipBehavior: Clip.hardEdge,
      decoration: MagnifierDecoration(
        opacity: opacity,
        shape: const StadiumBorder(),
        shadows: const [
          flutter.BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2)),
          flutter.BoxShadow(color: Color(0x1F000000), blurRadius: 1, offset: Offset(0, 1)),
        ],
      ),
      child: const Div(style: Style(bgColor: Color(0x0EFFFFFF))),
    );
  }
}
