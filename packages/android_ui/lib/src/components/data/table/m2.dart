part of 'index.dart';

abstract final class _SkinTable {
  static TableStyle styleFor(BuildContext context, {double? height, TableThemeData? themeData}) {
    final vars = Div.of(context);
    final theme = (vars.getVar<TableThemeData>(Tokens.table) ?? const TableThemeData()).merge(themeData);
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
      frame: .new(border: .all(borderColor: outline)),
      table: .new(fontSize: 14, lineHeight: 20 / 14, color: vars.currentColor, bgColor: vars.currentBgColor),
      cell: cell,
      header: cell
          .merge(
            Style(
              color: secondary,
              fontSize: 12,
              fontWeight: .w500,
              border: .only(borderBottom: line),
            ),
          )
          .merge(theme.headerStyle),
      row: Style(
        border: .only(borderBottom: line),
        onSelected: Style(bgColor: vars.primary.withValues(alpha: .06))
            .merge(AndroidRippleExt.feedback(vars.primary, hoverOpacity: .10)),
      ).merge(AndroidRippleExt.feedback(vars.currentColor)).merge(theme.rowStyle),
      stripeRow: .new(bgColor: vars.currentColor.withValues(alpha: .04)),
      currentRow:
          Style(
                color: vars.primary,
                iconColor: vars.primary,
                bgColor: vars.primary.withValues(alpha: .08),
                onFocusVisible: .new(bgColor: vars.primary.withValues(alpha: .16)),
              )
              .merge(AndroidRippleExt.feedback(vars.primary, hoverOpacity: .12, pressOpacity: .20))
              .merge(theme.currentRowStyle),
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
        color: vars.primary.isDark ? vars.white : vars.black,
        iconColor: vars.primary.isDark ? vars.white : vars.black,
        border: .all(borderColor: vars.primary),
      ),
      sort: .new(width: 18, height: 18, iconSize: 18, alignment: .center, color: hint),
      sortActive: .new(color: vars.primary),
      // 只收紧点击热区；让 AndroidIconButton 的波纹像行内编辑按钮一样继续向外扩散。
      expand: .new(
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
  }
}
