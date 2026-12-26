import 'package:flutter/painting.dart' as flutter show BorderSide, BoxShadow;

import '../../../../flutter_widgets.dart';
import '../../../cores/div/index.dart' show Div;
import '../../style/style.dart' show Style;

part 'android.dart';
part 'ios.dart';

/// 按选区定位使用的尺寸绘制镜框。采样偏移以避让后的镜框中心为原点，透明度为 0 到 1。
typedef SelectionMagnifierBuilder = Widget Function(
  BuildContext context, {
  required Size size,
  required Offset focalPointOffset,
  required double opacity,
});
