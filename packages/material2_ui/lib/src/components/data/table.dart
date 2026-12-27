import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/ripple.dart';
import '../../theme.dart';
import '../basic/icon.dart';
import '../basic/icon_button.dart';
import '../form/checkbox.dart';

/// 表格常用结构面的共享外观，尺寸等完整配置用 styleBuilder 调整。
@immutable
class M2TableThemeData {
  const M2TableThemeData({this.rowStyle, this.currentRowStyle, this.headerStyle});

  /// 普通数据行，包括悬停和底线。
  final Style? rowStyle;

  /// 当前行，包括主色、背景和状态反馈。
  final Style? currentRowStyle;

  /// 表头文字和底线。
  final Style? headerStyle;

  /// 按字段合并结构面，未覆盖的样式属性继续继承。
  M2TableThemeData merge(M2TableThemeData? other) => other == null
      ? this
      : M2TableThemeData(
          rowStyle: rowStyle?.merge(other.rowStyle) ?? other.rowStyle,
          currentRowStyle: currentRowStyle?.merge(other.currentRowStyle) ?? other.currentRowStyle,
          headerStyle: headerStyle?.merge(other.headerStyle) ?? other.headerStyle,
        );
}

/// Material 2 数据表。数据、排序、选择、编辑槽位和虚拟滚动均由基础 Table 管理。
class const M2Table({
  super.key,

  /// 长期持有的基础控制器，卸载视图之后再释放。
  required final TableController controller,

  /// 整表高度；省略时沿用基础表格的自然高度与父约束。
  final double? height,

  /// 基础用户交互事件，不拦截或重复派发。
  final TableEvent event = const TableEvent(),

  /// 共享主题后的局部结构面外观。
  final M2TableThemeData? themeData,

  /// 在完整 M2 预设上 copyWith，例如开启斑马纹或固定列投影，不丢失其他默认值。
  final TableStyle Function(TableStyle defaults)? styleBuilder,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final defaults = styleFor(context, height: height, themeData: themeData);
    final style = styleBuilder?.call(defaults) ?? defaults;
    final icons = M2PlatformIcons.resolve(context);
    final hit = style.controlHitSize;
    final checkboxStyle = Style(width: hit, height: hit, minWidth: hit, minHeight: hit);
    // 默认和表外复选框使用同一套三态字形。仅显式换肤或使用其他图标集时替换标记。
    final customMarker =
        icons is! M2PlatformIcons ||
        style.selection != defaults.selection ||
        style.selectionActive != defaults.selectionActive;
    return Table(
      controller: controller,
      event: event,
      style: style,
      checkboxBuilder: (box) => M2Checkbox<bool>.toggle(
        controlled: true,
        value: box.value,
        indeterminate: box.indeterminate,
        disabled: box.disabled,
        semanticLabel: box.semanticLabel,
        event: box.event,
        onChanged: box.onChanged,
        style: checkboxStyle,
        markerBuilder: customMarker ? box.builder : null,
      ),
      expandButtonBuilder: (button) => M2IconButton(
        icon: button.child!,
        disabled: button.disabled,
        expanded: button.expanded,
        semanticLabel: button.semanticLabel,
        event: button.event,
        style: style.expand,
      ),
      sortHeaderBuilder: (header) =>
          header.withRipple(color: style.sortActive.iconColor ?? style.sortActive.color, opacity: .12),
      icons: icons == null
          ? null
          : (
              check: icons.check,
              remove: icons.remove,
              expand: icons.tableExpand,
              ascending: icons.sortAscending,
              descending: icons.sortDescending,
            ),
      unsortedIcon: icons is M2PlatformIcons ? Icons.unfold_more : null,
      labels: const (selectAll: '选择所有可选行', select: '选择行', details: '行详情', ascending: '升序', descending: '降序'),
    );
  });

  /// 在已安装配色的作用域中解析完整预设，可供基础 Table 或自定义组合复用。
  static TableStyle styleFor(BuildContext context, {double? height, M2TableThemeData? themeData}) {
    final vars = Div.of(context);
    final theme = (vars.getVar<M2TableThemeData>(M2TableThemeData) ?? const M2TableThemeData()).merge(themeData);
    final secondary = vars.currentColor.withValues(alpha: .60);
    final hint = vars.currentColor.withValues(alpha: .54);
    final outline = vars.currentColor.withValues(alpha: .12);
    final rowHeight = (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(20) + 28;
    final line = BorderSide(borderColor: outline);
    const cell = Style(maxLines: 1, textOverflow: .ellipsis, softWrap: false);
    return TableStyle(
      height: height,
      rowHeight: rowHeight,
      headerHeight: rowHeight + 8,
      cellPadding: .symmetric(horizontal: 16),
      minColumnWidth: 48,
      controlHitSize: 40,
      border: false,
      gridLines: false,
      // 基础皮肤的此开关也门禁 row.border；M2 保留行底线，但不绘制纵向网格。
      horizontalGridLines: true,
      verticalGridLines: false,
      frame: Style(border: Border.all(borderColor: outline)),
      table: Style(fontSize: 14, lineHeight: 20 / 14, color: vars.currentColor, bgColor: vars.currentBgColor),
      cell: cell,
      header: cell
          .merge(
            Style(
              color: secondary,
              fontSize: 12,
              fontWeight: .w500,
              border: Border.only(borderBottom: line),
            ),
          )
          .merge(theme.headerStyle),
      row: Style(
        border: Border.only(borderBottom: line),
        onHover: Style(bgColor: vars.currentColor.withValues(alpha: .04)),
        onSelected: Style(
          bgColor: vars.primary.withValues(alpha: .06),
          onHover: Style(bgColor: vars.primary.withValues(alpha: .10)),
        ),
      ).merge(theme.rowStyle),
      stripeRow: Style(bgColor: vars.currentColor.withValues(alpha: .04)),
      currentRow: Style(
        color: vars.primary,
        iconColor: vars.primary,
        bgColor: vars.primary.withValues(alpha: .08),
        onHover: Style(bgColor: vars.primary.withValues(alpha: .12)),
        onTap: Style(bgColor: vars.primary.withValues(alpha: .20)),
        onFocusVisible: Style(bgColor: vars.primary.withValues(alpha: .16)),
      ).merge(theme.currentRowStyle),
      expanded: Style(padding: .all(16), color: vars.currentColor),
      summary: Style(
        fontWeight: .w500,
        border: Border.only(borderTop: line),
      ),
      empty: Style(alignment: .center, color: secondary),
      loading: Style(alignment: .center, color: secondary),
      loadError: Style(alignment: .center, color: vars.error),
      fixedDividerColor: outline,
      selection: Style(
        width: 18,
        height: 18,
        alignment: .center,
        border: Border.all(borderColor: hint, borderWidth: 2),
        borderRadius: .circular(2),
      ),
      selectionActive: Style(
        iconSize: 18,
        bgColor: vars.primary,
        color: vars.primary.isDark ? vars.white : vars.black,
        iconColor: vars.primary.isDark ? vars.white : vars.black,
        border: Border.all(borderColor: vars.primary),
      ),
      sort: Style(width: 18, height: 18, iconSize: 18, alignment: .center, color: hint),
      sortActive: Style(color: vars.primary),
      // 只收紧点击热区；让 M2IconButton 的波纹像行内编辑按钮一样继续向外扩散。
      expand: Style(
        width: 40,
        height: 40,
        iconSize: 22,
        alignment: .center,
        borderRadius: .circular(20),
        color: secondary,
      ),
    );
  }
}
