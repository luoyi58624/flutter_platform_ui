import 'package:core_widgets/core_widgets.dart';
import 'package:flutter/painting.dart' as flutter show BorderSide, BoxShadow;

/// Material 2 的平台预设；内核仅依赖抽象的 [MagnifierStyle]。
abstract class MaterialMagnifierStyle extends MagnifierStyle {
  const MaterialMagnifierStyle();

  /// Android 和 Fuchsia 共用的胶囊形镜框，放大 1.25 倍。
  const factory MaterialMagnifierStyle.android() = _AndroidMagnifierStyle;

  /// iOS 的蓝色描边镜框，按原始比例显示采样区域。
  const factory MaterialMagnifierStyle.ios() = _IosMagnifierStyle;
}

class _AndroidMagnifierStyle extends MaterialMagnifierStyle {
  const _AndroidMagnifierStyle();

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

class _IosMagnifierStyle extends MaterialMagnifierStyle {
  const _IosMagnifierStyle();

  @override
  Size get size => const Size(80, 47.5);

  @override
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity}) {
    return RawMagnifier(
      size: size,
      focalPointOffset: focalPointOffset,
      magnificationScale: 1,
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
}
