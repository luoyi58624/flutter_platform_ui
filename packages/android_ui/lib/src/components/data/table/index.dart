import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TableState, CheckboxBuilder;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';
import '../../basic/icon/index.dart';

part 'm2.dart';
part 'm3.dart';
part 'theme.dart';

/// Material 表格沿用公共表格的交互、布局与语义，只提供三态标记、按压反馈和皮肤。
class AndroidTableState extends TableState {
  bool _customMarker = false;

  @override
  ({String selectAll, String select, String details, String ascending, String descending}) get labels =>
      super.labels ?? const (selectAll: '选择所有可选行', select: '选择行', details: '行详情', ascending: '升序', descending: '降序');

  @override
  Object? get unsortedIcon =>
      super.unsortedIcon ?? (Components.instance.icons is AndroidPlatformIcons ? Icons.unfold_more : null);

  @override
  Style get checkboxStyle {
    final hit = style.controlHitSize;
    return .new(width: hit, height: hit, minWidth: hit, minHeight: hit);
  }

  @override
  CheckboxBuilder? get checkboxBuilder =>
      widget.style != null || _customMarker || Components.instance.icons is! AndroidPlatformIcons
      ? super.checkboxBuilder
      : null;

  @override
  Widget buildExpandButton(Div button) =>
      button.withRipple(center: true, radius: context.useM3 ? 20 : 32, hoverRadius: context.useM3 ? 20 : 24);

  @override
  Widget buildSortHeader(Div header) => header.withRipple(
    color: style.sortActive.iconColor ?? style.sortActive.color,
    opacity: context.useM3 ? null : .12,
  );

  @override
  TableStyle buildDefaultStyle() {
    final vars = Div.of(context);
    final theme = vars.getVar<TableThemeData>(Tokens.table);
    final m3 = context.useM3;
    final (normal, current) = m3 ? vars._m3Rows() : vars._m2Rows();
    final secondary = m3 ? vars.iconColor : vars.currentColor.withValues(alpha: .60);
    final hint = m3 ? vars.iconColor : vars.currentColor.withValues(alpha: .54);
    final outline = m3 ? vars.dividerColor : vars.currentColor.withValues(alpha: .12);
    final rowHeight = (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(20) + 28;
    final line = BorderSide(borderColor: outline);
    final checkInk = m3
        ? vars.onFill(vars.primary)
        : vars.primary.isDark
        ? white
        : black;
    const cell = Style(maxLines: 1, textOverflow: .ellipsis, softWrap: false);
    final defaults = TableStyle(
      rowHeight: rowHeight,
      headerHeight: rowHeight + 8,
      cellPadding: .symmetric(horizontal: 16),
      minColumnWidth: 48,
      controlHitSize: 40,
      border: false,
      gridLines: false,
      // 基础皮肤的此开关也门禁 row.border；保留行底线，但不绘制纵向网格。
      horizontalGridLines: true,
      verticalGridLines: false,
      frame: .new(border: .all(borderColor: outline)),
      table: .new(
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: m3 ? .25 : null,
        color: vars.currentColor,
        bgColor: vars.currentBgColor,
      ),
      cell: cell,
      header: cell
          .merge(
            Style(
              color: secondary,
              fontSize: m3 ? 14 : 12,
              bgColor: m3 ? vars.surfaceContainer : null,
              fontWeight: .w500,
              border: .only(borderBottom: line),
            ),
          )
          .merge(theme?.headerStyle),
      row: Style(border: .only(borderBottom: line)).merge(normal).merge(theme?.rowStyle),
      stripeRow: .new(bgColor: vars.currentColor.withValues(alpha: .04)),
      currentRow: current.merge(theme?.currentRowStyle),
      expanded: .new(padding: .all(16), color: vars.currentColor),
      summary: .new(
        fontWeight: .w500,
        border: .only(borderTop: line),
      ),
      empty: .new(alignment: .center, textAlign: .center, color: secondary),
      loading: .new(alignment: .center, color: secondary),
      loadError: .new(alignment: .center, color: vars.error),
      fixedDividerColor: outline,
      selection: .new(
        width: 18,
        height: 18,
        alignment: .center,
        border: .all(borderColor: hint, borderWidth: 2),
        borderRadius: .circular(2),
      ),
      selectionActive: .new(
        iconSize: 18,
        bgColor: vars.primary,
        color: checkInk,
        iconColor: checkInk,
        border: .all(borderColor: vars.primary),
      ),
      sort: .new(width: 18, height: 18, iconSize: 18, alignment: .center, color: hint),
      sortActive: .new(color: vars.primary),
      // 只收紧点击热区；让箭头的波纹像行内编辑按钮一样继续向外扩散。
      expand: .new(
        cursor: SystemMouseCursors.click,
        clipBehavior: .none,
        width: 40,
        height: 40,
        iconSize: 22,
        alignment: .center,
        borderRadius: .circular(20),
        color: secondary,
        userSelect: .none,
        onDisabled: const .new(opacity: .36, cursor: SystemMouseCursors.forbidden),
      ),
    );
    final style = theme is AndroidTableThemeData ? theme.styleBuilder?.call(defaults) ?? defaults : defaults;
    _customMarker = style.selection != defaults.selection || style.selectionActive != defaults.selectionActive;
    return style;
  }
}
