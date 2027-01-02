import 'package:core_widgets/flutter_widgets.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElModelGenerator;

import '../style/box_shadow.dart' show BoxShadow;
import '../style/style.dart';

part 'table.g.dart';

/// 表格的布局与外观。整表的边框、圆角等放在 [table]；通过 [copyWith] 局部覆盖。
///
/// 省略参数沿用原值，可空字段传 null 时清空，尺寸字段接受 num。
/// 业务数据和请求状态仍由调用方管理。
@ElModelGenerator.copy(generateEquality: false, merge: false, useAbsent: true)
@immutable
class const TableStyle({
  // 尺寸与密度

  /// 表格高度；表头、固定行与合计行钉在两端，数据行在中间滚动。
  ///
  /// null 表示按内容高度排版：父级给了高度上限时最多占到上限、超出部分滚动，
  /// 父级高度无界时全部数据行依次排开。
  final double? height,

  /// 数据行默认高度。
  final double rowHeight = 40,

  /// 是否让数据行按单元格内容自动增高；rowHeight 此时作为最小高度。
  ///
  /// 行高靠整行单元格实测得出，所以开启后每个可见行都挂载全部列，横向不再只挂载可见列。
  final bool autoRowHeight = false,

  /// 表头默认高度；null 表示跟随解析后的数据行高度。
  final double? headerHeight,

  /// 表头与数据单元格默认内边距。
  final EdgeInsetsGeometry cellPadding = const .symmetric(horizontal: 12),

  /// 未声明列宽时使用的默认最小列宽。
  final double minColumnWidth = 80,

  /// 行列尺寸调整手柄的默认命中热区。
  final double resizeHitSize = 8,

  /// 未由列或列类型声明时，普通列是否默认允许拖拽调整宽度。
  final bool columnResizable = false,

  /// 选择、单选等行内控件的命中尺寸，上层可按移动或桌面密度调整。
  final double controlHitSize = 28,
  // 网格线

  /// 横纵网格线总开关；方向开关未声明时跟随此值。
  final bool gridLines = true,

  /// 是否绘制数据行之间的横向网格线；null 跟随 [gridLines]。
  ///
  /// 关闭时摘掉 [row] 与 [expanded] 自带的下边框（表头与合计行的横线属于各自样式，
  /// 不受本开关影响）；[rowDivider] 非 null 时由它接管横线外观。
  final bool? horizontalGridLines,

  /// 是否绘制列之间的纵向网格线；null 跟随 [gridLines]。
  ///
  /// 竖线外观由 [columnDivider] 决定：未声明该样式时即便开关为 true 也不出线
  /// （默认皮肤不画竖线，与历史外观一致）。
  final bool? verticalGridLines,

  /// 横向网格线样式，叠加到每个数据行与展开详情上；null 表示沿用 [row] 与
  /// [expanded] 自带的下边框。
  final Style? rowDivider,

  /// 纵向网格线样式，叠加到每个表头与数据单元格左侧；null 表示不绘制。
  final Style? columnDivider,
  // 结构面

  /// 表格根节点样式，包括外框、圆角、阴影和裁剪。
  final Style table = const .new(),

  /// 表头样式。
  final Style header = const .new(
    bgColor: .new(0xfff6f7f8),
    color: .new(0xff3f4650),
    fontWeight: .w600,
    border: .only(borderBottom: .new(borderColor: .new(0xffd8dce1))),
  ),

  /// 数据行样式，悬停和暗色外观可使用 Style 状态变体。
  final Style row = const .new(
    border: .only(borderBottom: .new(borderColor: .new(0xffe3e6ea))),
    onHover: .new(bgColor: .new(0xfff2f4f6)),
  ),

  /// 是否为交替数据行绘制斑马纹。
  final bool stripe = false,

  /// 斑马纹行样式；[stripe] 为 true 时叠加在奇数展示序号的数据行上。
  final Style stripeRow = const .new(bgColor: .new(0xfffafbfc)),

  /// 当前行叠加的样式；传 null 不高亮，不影响控制器记录当前行。
  final Style? currentRow = const .new(bgColor: .new(0xffe8edf3)),

  /// 展开详情区域样式。
  final Style expanded = const .new(
    padding: .symmetric(horizontal: 12, vertical: 12),
    bgColor: .new(0xfffafbfc),
    color: .new(0xff3f4650),
    border: .only(borderBottom: .new(borderColor: .new(0xffe3e6ea))),
    onDark: .new(
      bgColor: .new(0xff20242b),
      color: .new(0xffe5e7eb),
      border: .only(borderBottom: .new(borderColor: .new(0xff3a4049))),
    ),
  ),

  /// 数据单元格样式。
  final Style cell = const .new(),

  /// 表头单元格独立样式；null 沿用 [cell]。
  final Style? _headerCell,

  /// 见 [draggingHeaderCell]。
  final Style? _draggingHeaderCell,

  /// 见 [groupHeader]。
  final Style? _groupHeader,

  /// 固定在底部的合计行样式。
  final Style summary = const .new(
    fontWeight: .w600,
    border: .only(borderTop: .new(borderColor: .new(0xffd8dce1))),
  ),
  // 非数据态

  /// 空数据区域样式。
  final Style empty = const .new(alignment: .center, textAlign: .center, color: .new(0xff727984)),

  /// 空数据区域高度；null 表示使用两倍最小行高。
  final double? emptyHeight,
  // 固定列

  /// 固定列与滚动列之间的分隔线颜色。
  final Color? fixedDividerColor,

  /// 固定列与滚动列之间的分隔线宽度。
  final double fixedDividerWidth = 1,

  /// 固定列在遮挡侧绘制的阴影。
  final List<BoxShadow>? fixedColumnShadow,
  // 行内控件

  /// 选择控件样式。
  final Style selection = const .new(
    width: 14,
    height: 14,
    alignment: .center,
    bgColor: .new(0xffffffff),
    border: .all(borderColor: .new(0xffaeb4bd)),
    borderRadius: .all(.circular(2)),
  ),

  /// 选择控件选中或半选时叠加的普通样式。
  final Style selectionActive = const .new(
    iconSize: 12,
    iconColor: .new(0xffffffff),
    bgColor: .new(0xff374151),
    border: .all(borderColor: .new(0xff374151)),
  ),

  /// 排序控件样式。
  final Style sort = const .new(width: 20, height: 10, alignment: .center, color: .new(0xffaeb4bd)),

  /// 排序方向激活时叠加的普通样式。
  final Style sortActive = const .new(color: .new(0xff374151)),

  /// 展开控件样式。
  final Style expand = const .new(
    width: 28,
    height: 28,
    alignment: .center,
    color: .new(0xff727984),
    userSelect: .none,
    cursor: SystemMouseCursors.click,
    onDisabled: .new(opacity: .36, cursor: SystemMouseCursors.forbidden),
  ),

  /// 尺寸调整手柄样式。
  final Style resize = const .new(cursor: SystemMouseCursors.resizeColumn),

  /// 行高调整手柄样式。
  final Style rowResize = const .new(cursor: SystemMouseCursors.resizeRow),
}) with _$TableStyle {
  this : assert(height == null || height > 0, 'height 必须是正数。');

  /// 单元格左右内边距的总和，方向性边距不需要折算为物理左右。
  double get cellHorizontalPadding => cellPadding.horizontal;

  /// 表头单元格样式；未声明时沿用 [cell]。
  Style get headerCell => _headerCell ?? cell;

  /// 拖动换序中的表头表面；未声明时复用表头行背景，确保透明单元格移动后仍有实体底色。
  Style get draggingHeaderCell => _draggingHeaderCell ?? header;

  /// 多级表头中的分组单元格样式；未声明时沿用普通表头外观。
  Style get groupHeader => _groupHeader ?? header;
}
