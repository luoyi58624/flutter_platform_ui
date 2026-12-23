import 'package:flutter/painting.dart' as flutter show BorderSide, BoxShadow;

import '../../components/index.dart' show MagnifierSpec;
import '../../official_widgets.dart';

/// iOS 的蓝色描边镜框，按原始比例显示采样区域。
MagnifierSpec buildIosMagnifier(BuildContext context) {
  const size = Size(80, 47.5);
  return (
    size: size,
    build: ({required focalPointOffset, required opacity}) => RawMagnifier(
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
    ),
  );
}
