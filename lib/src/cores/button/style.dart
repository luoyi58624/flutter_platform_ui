import 'package:el_annotation/el_annotation.dart' show $absent, ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../official_widgets.dart';
import '../div/index.dart' show ElStyle;

part 'style.g.dart';

/// 按钮外观。实例可复用品牌样式，也可以只覆盖部分字段。
@ElModelGenerator.copy()
@immutable
class ElButtonStyle with _$ElButtonStyle {
  const ElButtonStyle({this.style, this.spacing, this.blockMinHeight})
    : assert(spacing == null || spacing >= 0),
      assert(blockMinHeight == null || blockMinHeight >= 0);

  /// 按钮表面、文字及图标样式。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? style;

  /// 普通按钮前缀、正文、后缀之间的距离。
  final double? spacing;

  /// 普通按钮与组内按钮的块级最小高度，留空时跟随表面样式。
  final double? blockMinHeight;
}
