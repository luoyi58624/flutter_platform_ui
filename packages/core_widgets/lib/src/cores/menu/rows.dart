part of 'menu.dart';

/// 每次构建只解析一次列宽、占位策略和行样式。此处不处理焦点、手势或浮层。
class _MenuRows {
  /// 只在移交给前景的返回首行中声明，不影响同一面板的子命令。
  static const backIconKey = #baseWidgetsMenuBackIcon;
  _MenuRows(this.style, List<MenuItem> items, {required this.mobile})
    : fallbackItemStyle = mobile ? _touchItem : _defaultItem,
      showLeading = _showSlot(
        items,
        style.leadingPolicy,
        (item) => item.leading != null || item.selected && style.selectedIcon != null,
      ),
      showTrailing = _showSlot(
        items,
        style.trailingPolicy,
        (item) => item.trailing != null || item.children.isNotEmpty || item.showsCheck(style),
      ),
      showShortcut = _showSlot(items, style.shortcutPolicy, (item) => item.shortcut != null),
      leadingWidth = _slotWidth(style.leadingStyle),
      trailingWidth = _trailingWidth(style, items),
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
  final bool mobile;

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

  /// 统一列宽时只测一次标记；逐行排布时，普通箭头不为其他行的勾选框让位。
  static double _trailingWidth(MenuStyle style, List<MenuItem> items) {
    final width = _slotWidth(style.trailingStyle);
    final mark = style.checkIndicator;
    if (mark == null || style.trailingPolicy == .hidden) return width;
    assert(mark.width.isFinite && mark.width >= 0, '菜单勾选槽位需要有限、非负的宽度');
    if (style.trailingPolicy == .none || width >= mark.width) return width;
    return items.any((item) => item.showsCheck(style)) ? mark.width : width;
  }

  Widget _slot(Object? icon, Style? style, double width) => Div(
    style: .new(width: width),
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

  static const _prefix = ValueKey('menu-leading');
  static const _shortcut = ValueKey('menu-shortcut');
  static const _suffix = ValueKey('menu-trailing');
  late final _emptyLeading = SizedBox(key: _prefix, width: leadingWidth + leadingGap);
  late final _emptyTrailing = SizedBox(key: mobile ? null : _suffix, width: trailingWidth + trailingGap);

  /// 桌面行不会移交为返回首行。空槽和间距合成一个固定宽度，不创建样式节点。
  Widget _leading(Object? icon, Object? back) {
    if (!mobile && icon == null) return _emptyLeading;
    final original = _slot(icon, style.leadingStyle, leadingWidth);
    return Padding(
      key: _prefix,
      padding: EdgeInsetsDirectional.only(end: leadingGap),
      child: mobile
          ? IndexedStack(
              index: back == null ? 0 : 1,
              alignment: .center,
              children: [original, _slot(back, style.leadingStyle, leadingWidth)],
            )
          : original,
    );
  }

  /// 只有内置箭头使用默认尺寸，业务提供的后缀和子菜单图标仍按原样式排版。
  Widget _trailing(BuildContext context, MenuItem item, MenuCheckIndicator? mark, double width) {
    if (mark != null) {
      return Padding(
        key: mobile ? null : _suffix,
        padding: EdgeInsetsDirectional.only(start: trailingGap),
        child: SizedBox(
          width: width,
          child: ExcludeSemantics(
            child: Center(heightFactor: 1, child: mark.build(context, item.selected, item.disabled)),
          ),
        ),
      );
    }
    final arrow = item.trailing == null;
    if (arrow && item.children.isEmpty) return _emptyTrailing;
    final icon = item.trailing ?? style.submenuIcon ?? (Directionality.of(context) == .rtl ? '‹' : '›');
    return Padding(
      key: mobile ? null : _suffix,
      padding: EdgeInsetsDirectional.only(start: trailingGap),
      child: _slot(icon, arrow ? _submenuStyle : style.trailingStyle, trailingWidth),
    );
  }

  /// 触屏移交时才订阅返回图标变量；桌面级联没有返回行，避免每个命令订阅父级样式。
  Widget build(BuildContext context, MenuItem item, Style rowStyle, Object? title) {
    if (!mobile) return _row(context, item, rowStyle, title, null);
    return Builder(
      builder: (context) => _row(context, item, rowStyle, title, Div.of(context).getVar<Object>(backIconKey)),
    );
  }

  Widget _row(BuildContext context, MenuItem item, Style rowStyle, Object? title, Object? back) {
    final normalLeading = showLeading(item);
    final normalTrailing = showTrailing(item);
    final normalShortcut = showShortcut(item);
    final mark = normalTrailing && item.showsCheck(style) ? style.checkIndicator : null;
    final endWidth = mark != null && style.trailingPolicy == .none ? mark.width : trailingWidth;
    final hasLeading = back != null || normalLeading;
    final hasTrailing = back == null && normalTrailing;
    final hasShortcut = back == null && normalShortcut;
    final insets = (rowStyle.padding?.horizontal ?? 0) + (rowStyle.margin?.horizontal ?? 0);
    // 返回首行要隐藏后两列并保留业务 State；桌面只挂载可见内容。
    Widget keep(Key key, Widget child) => mobile ? Offstage(key: key, offstage: back != null, child: child) : child;

    return Row(
      children: [
        if (hasLeading)
          _leading(normalLeading ? item.leading ?? (item.selected ? style.selectedIcon : null) : null, back),
        Expanded(
          key: const ValueKey('menu-title'),
          child: _MenuCell(
            column: hasShortcut ? .pairedTitle : .title,
            fixed: insets + (hasLeading ? leadingWidth + leadingGap : 0) + (hasTrailing ? endWidth + trailingGap : 0),
            child: Text(title, style: const .new(maxLines: 1, textOverflow: .ellipsis)),
          ),
        ),
        if (normalShortcut)
          keep(
            _shortcut,
            _MenuCell(
              key: mobile ? null : _shortcut,
              column: hasShortcut ? .shortcut : .hiddenShortcut,
              child: item.shortcut == null ? null : shortcutText(item.shortcut!.label),
            ),
          ),
        if (normalTrailing) keep(_suffix, _trailing(context, item, mark, endWidth)),
      ],
    );
  }
}
