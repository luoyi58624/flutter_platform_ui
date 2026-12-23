import 'package:flutter/painting.dart' as flutter show BoxShadow;

import '../../components/index.dart' show MagnifierSpec;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style;

/// Android 和 Fuchsia 共用的胶囊形放大镜。
MagnifierSpec buildAndroidMagnifier(BuildContext context) {
  const size = Size(100, 48);
  return (
    size: size,
    build: ({required focalPointOffset, required opacity}) => RawMagnifier(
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
    ),
  );
}
