import 'package:core_widgets/flutter_widgets.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElModelGenerator;

import '../style/style.dart';

part 'tree.g.dart';

/// 树的尺寸与各结构面的样式，默认不带颜色、边框或状态装饰。
///
/// 与表格一样使用 [copyWith] 调整预设；悬停、选中和焦点外观通过 [Style] 变体声明。
/// 行高固定，虚拟视口可按行号直接定位。
@ElModelGenerator.copy(generateEquality: false, merge: false, useAbsent: true)
@immutable
class const TreeStyle({
  /// 视口高度；省略时按内容取高，受父级最大高度限制。
  ///
  /// 父级高度无界时全部行依次排开，不进行纵向虚拟化。
  final double? height,

  /// 固定行高，自定义内容应放在这个高度内。
  final double rowHeight = 32,

  /// 每一级节点的缩进。
  final double indent = 24,

  /// 截断时希望保留的标签宽度；短标签只占实际宽度。默认 48。
  ///
  /// 超过 48 的部分最多用到半个窗口，为相邻层级和操作区留位。自然排版不受影响。
  final double labelReserve = 48,

  /// 行内容的基础内边距，层级缩进叠加在起始侧。
  final EdgeInsetsGeometry rowPadding = const EdgeInsetsDirectional.only(start: 8, end: 12),

  /// 整棵树的外观与约束。
  final Style tree = const .new(),

  /// 整行外观，支持 hovered、selected 等状态变体。
  final Style row = const .new(),

  /// 展开控件及叶子占位的样式，可覆盖尺寸、颜色与状态变体。
  final Style expand = const .new(),
}) with _$TreeStyle {
  this
    : assert(height == null || (height >= 0 && height < double.infinity)),
      assert(rowHeight > 0 && rowHeight < double.infinity),
      assert(indent >= 0 && indent < double.infinity),
      assert(labelReserve >= 0 && labelReserve < double.infinity);
}
