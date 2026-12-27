import 'package:core_widgets/flutter_widgets.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElModelGenerator;

import '../style/style.dart';

part 'tree.g.dart';

/// 树的尺寸与各结构面的样式，默认不带颜色、边框或状态装饰。
///
/// 与表格一样使用 [copyWith] 调整预设；悬停、选中和焦点外观通过 [Style] 变体声明。

@ElModelGenerator.copy(generateEquality: false, merge: false, useAbsent: true)
@immutable
class TreeStyle with _$TreeStyle {
  /// 创建树样式；行高固定，用于按行直接定位虚拟视口。
  const TreeStyle({
    this.height,
    this.rowHeight = 32,
    this.indent = 24,
    this.labelReserve = 48,
    this.rowPadding = const EdgeInsetsDirectional.only(start: 8, end: 12),
    this.tree = const Style(),
    this.row = const Style(),
    this.expand = const Style(),
  }) : assert(height == null || (height >= 0 && height < double.infinity)),
       assert(rowHeight > 0 && rowHeight < double.infinity),
       assert(indent >= 0 && indent < double.infinity),
       assert(labelReserve >= 0 && labelReserve < double.infinity);

  /// 视口高度；省略时按内容取高，受父级最大高度限制。
  ///
  /// 父级高度无界时全部行依次排开，不进行纵向虚拟化。
  final double? height;

  /// 固定行高，自定义内容应放在这个高度内。
  final double rowHeight;

  /// 每一级节点的缩进。
  final double indent;

  /// 截断时希望保留的标签宽度；短标签只占实际宽度。默认 48。
  ///
  /// 超过 48 的部分最多用到半个窗口，为相邻层级和操作区留位。自然排版不受影响。
  final double labelReserve;

  /// 行内容的基础内边距，层级缩进叠加在起始侧。
  final EdgeInsetsGeometry rowPadding;

  /// 整棵树的外观与约束。
  final Style tree;

  /// 整行外观，支持 hovered、selected 等状态变体。
  final Style row;

  /// 展开控件及叶子占位的样式，可覆盖尺寸、颜色与状态变体。
  final Style expand;
}
