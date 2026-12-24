part of '../menu.dart';

/// 每次构建只解析一次列宽、占位策略和行样式。此处不处理焦点、手势或浮层。
class _MenuRows {
  _MenuRows(this.style, List<MenuItem> items, {required bool mobile})
    : itemStyle = style.itemStyle ?? (mobile ? _touchItem : _defaultItem),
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
  final Style itemStyle;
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
    onTap: MobileActionStyle.pressed,
    onDisabled: Style(opacity: MobileActionStyle.disabledOpacity),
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
        final color = Div.of(context).textStyle.color;
        final foreground = color != null && color.isDark ? color.withValues(alpha: color.a * .54) : color;
        return Div(
          style: shortcutStyle.copyWith(color: foreground),
          child: label,
        );
      },
    );
  }

  /// 只有内置箭头使用默认尺寸，业务提供的后缀和子菜单图标仍按原样式排版。
  Widget _trailing(BuildContext context, MenuItem item) {
    final icon = item.trailing ?? (item.children.isEmpty ? null : style.submenuIcon);
    if (icon != null || item.children.isEmpty) return _slot(icon, style.trailingStyle, trailingWidth);
    return _slot(ComponentProvider.of(context).icons?.submenu, _submenuStyle, trailingWidth);
  }

  Widget build(BuildContext context, MenuItem item, Style rowStyle) {
    final hasLeading = showLeading(item);
    final hasTrailing = showTrailing(item);
    final hasShortcut = showShortcut(item);
    final shortcutLabel = hasShortcut ? item.shortcut?.label : null;
    final insets = (rowStyle.padding?.horizontal ?? 0) + (rowStyle.margin?.horizontal ?? 0);
    return Row(
      children: [
        if (hasLeading) ...[
          _slot(item.leading ?? (item.selected ? style.selectedIcon : null), style.leadingStyle, leadingWidth),
          Div(style: Style(width: leadingGap)),
        ],
        Expanded(
          child: _MenuCell(
            fixed:
                insets + (hasLeading ? leadingWidth + leadingGap : 0) + (hasTrailing ? trailingWidth + trailingGap : 0),
            child: Text(item.title, style: const Style(maxLines: 1, textOverflow: .ellipsis)),
          ),
        ),
        if (hasShortcut) _MenuCell(shortcut: true, child: shortcutLabel == null ? null : shortcutText(shortcutLabel)),
        if (hasTrailing) ...[Div(style: Style(width: trailingGap)), _trailing(context, item)],
      ],
    );
  }
}
