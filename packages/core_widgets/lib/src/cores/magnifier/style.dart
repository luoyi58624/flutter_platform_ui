import 'package:flutter/painting.dart' as flutter show BorderSide, BoxShadow;

import '../../../flutter_widgets.dart';
import '../div/index.dart' show Div, Style;

/// 放大镜的尺寸和绘制方式。同一份样式可由独立放大镜和选区复用。
@immutable
abstract class MagnifierStyle {
  /// 供自定义镜框继承。
  const MagnifierStyle();

  /// Android 和 Fuchsia 共用的胶囊形镜框，放大 1.25 倍。
  const factory MagnifierStyle.android() = _AndroidMagnifierStyle;

  /// iOS 的蓝色描边镜框，按原始比例显示采样区域。
  const factory MagnifierStyle.ios() = _IosMagnifierStyle;

  /// 镜框尺寸。选区在绘制前用它计算镜框位置、屏幕边界及句柄遮挡。
  Size get size;

  /// 在 [size] 范围内绘制镜框。采样偏移以镜框中心为原点，透明度范围为 0 到 1。
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity});
}

class _AndroidMagnifierStyle extends MagnifierStyle {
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

class _IosMagnifierStyle extends MagnifierStyle {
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
