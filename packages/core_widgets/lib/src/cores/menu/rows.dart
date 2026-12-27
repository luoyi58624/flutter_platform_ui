part of 'menu.dart';

/// 每次构建只解析一次列宽、占位策略和行样式。此处不处理焦点、手势或浮层。
class _MenuRows {
  /// 只在移交给前景的返回首行中声明，不影响同一面板的子命令。
  static const backIconKey = #baseWidgetsMenuBackIcon;
  _MenuRows(this.style, List<MenuItem> items, {required bool mobile})
    : fallbackItemStyle = mobile ? _touchItem : _defaultItem,
      showLeading = _showSlot(
        items,
        style.leadingPolicy,
        (item) => item.leading != null || item.selected && style.selectedIcon != null,
      ),
      showTrailing = _showSlot(
        items,
        style.trailingPolicy,
        (item) => item.trailing != null || item.children.isNotEmpty,
      ),
      showShortcut = _showSlot(items, style.shortcutPolicy, (item) => item.shortcut != null),
      leadingWidth = _slotWidth(style.leadingStyle),
      trailingWidth = _slotWidth(style.trailingStyle),
      trailingGap = style.trailingGap ?? 0,
      _submenuStyle = Style(iconSize: mobile ? 14 : 11).merge(style.trailingStyle),
      leadingGap = style.leadingGap ?? 0,
      shortcutStyle = Style(
        padding: EdgeInsetsDirectional.only(start: style.shortcutGap ?? 0),
        textAlign: .end,
        maxLines: 1,
        textOverflow: .ellipsis,
      ).merge(style.shortcutStyle);

  final MenuStyle style;

  /// 仅当面板和品牌都未提供行样式时使用，不能覆盖波纹等品牌反馈。
  final Style fallbackItemStyle;
  final Style shortcutStyle;
  final Style _submenuStyle;
  final bool Function(MenuItem) showLeading, showTrailing, showShortcut;
  final double leadingWidth, trailingWidth, leadingGap, trailingGap;

  static const _defaultItem = Style(
    alignment: AlignmentDirectional.centerStart,
    onFocus: Style(bgColor: Color(0x18000000)),
    onSelected: Style(bgColor: Color(0x18000000)),
    onDisabled: Style(opacity: 0.5),
  );

  // 未提供面板预设的独立 Menu 也只在触摸按下时反馈，不用焦点和展开状态着色。
  static const _touchItem = Style(
    alignment: AlignmentDirectional.centerStart,
    onTap: Style(bgColor: Color(0x18000000)),
    onDisabled: Style(opacity: .5),
  );

  /// 每层只检查一次整列是否有内容，只有 none 需要逐行决定是否占位。
  static bool Function(MenuItem) _showSlot(
    List<MenuItem> items,
    MenuSlotPolicy? policy,
    bool Function(MenuItem) present,
  ) {
    if (policy == .none) return present;
    final visible = policy == .always || (policy != .hidden && items.any(present));
    return (_) => visible;
  }

  static double _slotWidth(Style? style) => Style.resolveLength(style?.width, double.infinity) ?? style?.iconSize ?? 16;

  Widget _slot(Object? icon, Style? style, double width) => Div(
    style: Style(width: width),
    child: icon == null
        ? null
        : ExcludeSemantics(
            child: Div(style: style, child: icon),
          ),
  );

  Widget shortcutText(String label) {
    if (style.shortcutStyle == null || shortcutStyle.color != null || shortcutStyle.opacity != null) {
      return Div(style: shortcutStyle, child: label);
    }
    // 在行内订阅级联文字色，让焦点、按压和子菜单选中态共用同一套判断。
    return Builder(
      builder: (context) {
        final row = Div.of(context);
        var foreground = row.getVar<Color>(Tokens.menuShortcutColor);
        if (foreground == null) {
          final color = row.textStyle.color;
          foreground = color != null && color.isDark ? color.withValues(alpha: color.a * .54) : color;
        }
        return Div(
          style: shortcutStyle.copyWith(color: foreground),
          child: label,
        );
      },
    );
  }

  /// 只有内置箭头使用默认尺寸，业务提供的后缀和子菜单图标仍按原样式排版。
  Widget _trailing(BuildContext context, MenuItem item) {
    if (item.trailing != null || item.children.isEmpty) return _slot(item.trailing, style.trailingStyle, trailingWidth);
    final icon = style.submenuIcon ?? (Directionality.of(context) == .rtl ? '‹' : '›');
    return _slot(icon, _submenuStyle, trailingWidth);
  }

  Widget build(BuildContext context, MenuItem item, Style rowStyle) => Builder(
    builder: (context) {
      final back = Div.of(context).getVar<Object>(backIconKey);
      final normalLeading = showLeading(item);
      final normalTrailing = showTrailing(item);
      final normalShortcut = showShortcut(item);
      final hasLeading = back != null || normalLeading;
      final hasTrailing = back == null && normalTrailing;
      final hasShortcut = back == null && normalShortcut;
      final insets = (rowStyle.padding?.horizontal ?? 0) + (rowStyle.margin?.horizontal ?? 0);
      return Row(
        children: [
          if (hasLeading) ...[
            IndexedStack(
              key: const ValueKey('menu-leading'),
              index: back == null ? 0 : 1,
              alignment: Alignment.center,
              children: [
                _slot(
                  normalLeading ? item.leading ?? (item.selected ? style.selectedIcon : null) : null,
                  style.leadingStyle,
                  leadingWidth,
                ),
                _slot(back, style.leadingStyle, leadingWidth),
              ],
            ),
            Div(
              key: const ValueKey('menu-leading-gap'),
              style: Style(width: leadingGap),
            ),
          ],
          Expanded(
            key: const ValueKey('menu-title'),
            child: _MenuCell(
              column: hasShortcut ? .pairedTitle : .title,
              fixed:
                  insets +
                  (hasLeading ? leadingWidth + leadingGap : 0) +
                  (hasTrailing ? trailingWidth + trailingGap : 0),
              child: Text(item.title, style: const Style(maxLines: 1, textOverflow: .ellipsis)),
            ),
          ),
          if (normalShortcut)
            Offstage(
              key: const ValueKey('menu-shortcut'),
              offstage: !hasShortcut,
              child: _MenuCell(
                column: hasShortcut ? .shortcut : .hiddenShortcut,
                child: item.shortcut == null ? null : shortcutText(item.shortcut!.label),
              ),
            ),
          if (normalTrailing)
            Offstage(
              key: const ValueKey('menu-trailing'),
              offstage: !hasTrailing,
              child: Row(
                mainAxisSize: .min,
                children: [
                  Div(style: Style(width: trailingGap)),
                  _trailing(context, item),
                ],
              ),
            ),
        ],
      );
    },
  );
}
