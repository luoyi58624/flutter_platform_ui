part of 'menu.dart';

/// 一次解析最近 Windows 预设与明暗模式，四种入口共享同一面板、命令列和状态配色。
class _MenuSkin {
  _MenuSkin(BuildContext context, {EdgeInsets? viewportPadding})
    : inline = viewportPadding != null && _needsReturnRow(context, viewportPadding),
      aero = WinComponents.of(context).win7,
      dark = ThemeModeProvider.isDark(context),
      rtl = Directionality.of(context) == .rtl;

  final bool aero;
  final bool dark, rtl;
  final bool inline;

  /// 两列最窄面板也无法并排时使用核心菜单的返回首行，避免子孙浮层完全盖住父命令。
  /// 只按可用窗口和字体计算，不依赖根菜单当前宽度，以免切换模式后反复触发布局。
  static bool _needsReturnRow(BuildContext context, EdgeInsets padding) {
    final media = MediaQuery.maybeOf(context);
    if (media == null || media.size.isEmpty) return false;
    final available = PopupGeometry.viewport(media.size, media).width - padding.horizontal;
    final scale = media.textScaler.scale(12) / 12;
    return available < 2 * _minimum * (scale < 1 ? 1 : scale);
  }

  static const _minimum = 160.0;

  /// 行内返回图标与级联箭头一样使用本地矢量，并跟随 RTL 方向。
  static const backIcon = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="M7 3 2 8l5 5M2 8h12" fill="none" stroke="currentColor" '
    'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    matchTextDirection: true,
  );

  Color _tone(int light, int night) => Color(dark ? night : light);

  Color get _ink => _tone(0xff000000, 0xfff0f0f0);
  LinearGradient _vertical(Color top, Color bottom) => LinearGradient(angle: 180, colors: [top, bottom]);

  List<BoxShadow> get _bevel => [BoxShadow(color: _tone(0xb3ffffff, 0x2effffff), inset: true, spreadRadius: 2)];

  late final _highlight = aero
      ? Style(
          gradient: _vertical(_tone(0xfff2f8fc, 0xff52738a), _tone(0xffd8eaf5, 0xff36566d)),
          border: Border.all(borderColor: _tone(0xff7da2ce, 0xff719bbb)),
          borderRadius: .circular(3),
          boxShadow: _bevel,
        )
      : Style(bgColor: _tone(0xffffffff, 0xff404040));

  /// 业务选中用左栏勾选，展开高亮只应用于分支，不让选中的普通命令看起来仍在悬停。
  Style? branchStyle(BuildContext context, MenuItem item) =>
      item.children.isEmpty ? null : Style(onSelected: _highlight);

  /// 图标区用连续的面板内阴影绘制。外缘高光、暗线、底色逐层覆盖，避免在组头、
  /// 分隔线和滚动间隙处断开；行悬停时仍可自然覆盖分栏，不增加命中节点。
  List<BoxShadow> get _panelShadows {
    if (!aero) return const [BoxShadow(color: Color(0x29000000), offset: Offset(0, 2), blurRadius: 4)];
    BoxShadow rail(double width, Color color) =>
        BoxShadow(color: color, offset: Offset(rtl ? -width : width, 0), inset: true);
    return [
      const BoxShadow(color: Color(0x52000000), offset: Offset(2, 2), blurRadius: 4),
      rail(32, _tone(0xfffdfdfd, 0xff666666)),
      rail(31, _tone(0xffbdbdbd, 0xff242424)),
      rail(30, _tone(0xffeeeeee, 0xff404040)),
      ..._bevel,
    ];
  }

  /// 内核绘制的图标使用 Div 的 iconColor；自定义 Widget 还需要把同一颜色传给 Flutter，
  /// 否则在没有全局 IconTheme 的暗色菜单中会退回黑色。纯文字行保持原树。
  Widget decorateRow(BuildContext context, MenuItem item, Div row) {
    Widget body = row;
    if (item.leading is Widget || item.trailing is Widget) {
      final menu = context.widget;
      final color = row.style?.iconColor ?? (menu is Menu ? menu.style.style?.iconColor : null) ?? _ink;
      body = IconTheme.merge(
        data: IconThemeData(color: color),
        child: row,
      );
    }
    return item.selected
        ? CustomPaint(
            painter: _CheckFrame(aero: aero, dark: dark, rtl: rtl),
            child: body,
          )
        : body;
  }

  MenuStyle get panel {
    final fill = aero ? _tone(0xfff7f7f7, 0xff4b4b4b) : _tone(0xffeeeeee, 0xff2b2b2b);
    final edge = aero ? _tone(0xff707070, 0xff777777) : _tone(0xffa0a0a0, 0xff3f3f3f);
    return MenuStyle(
      style: Style(
        direction: rtl ? .rtl : .ltr,
        minWidth: inline ? 208 : _minimum,
        padding: aero ? .all(3) : .symmetric(vertical: 3, horizontal: 1),
        bgColor: fill,
        gradient: aero ? _vertical(fill, _tone(0xffe5e5e5, 0xff353535)) : null,
        border: Border.all(borderColor: edge),
        boxShadow: _panelShadows,
        color: _ink,
        iconColor: _ink,
        fontFamily: 'Segoe UI',
        fontWeight: .w400,
        fontSize: 12,
        userSelect: .none,
      ),
      itemStyle: Style(
        minHeight: inline ? 32 : 22,
        alignment: AlignmentDirectional.centerStart,
        padding: .symmetric(horizontal: aero ? 7 : 10),
        onFocus: _highlight,
        onTap: aero
            ? Style(
                gradient: _vertical(_tone(0xffc6ddea, 0xff31485a), _tone(0xffd9ebf7, 0xff3f6378)),
                borderRadius: .circular(3),
                border: Border.all(borderColor: _tone(0xff5d829d, 0xff7497b0)),
              )
            : Style(bgColor: _tone(0xffe6e6e6, 0xff4a4a4a)),
        onDisabled: const Style(opacity: .45),
      ),
      groupStyle: Style(
        padding: EdgeInsetsDirectional.fromSTEB(aero ? 34 : 35, 4, 8, 2),
        color: _tone(0xff545454, 0xffc8c8c8),
        fontWeight: .w600,
      ),
      dividerStyle: aero
          ? Style(
              height: 2,
              margin: const EdgeInsetsDirectional.fromSTEB(29, 2, 4, 2),
              bgColor: _tone(0xffffffff, 0xff666666),
              border: Border.only(borderTop: BorderSide(borderColor: _tone(0xffa0a0a0, 0xff242424))),
            )
          : Style(height: 1, margin: .symmetric(vertical: 2.5, horizontal: 5), bgColor: _tone(0xffc6c6c6, 0xff505050)),
      leadingPolicy: .always,
      leadingStyle: const Style(width: 16, iconSize: 16, alignment: .center),
      leadingGap: aero ? 11 : 9,
      trailingStyle: const Style(width: 12, iconSize: 10, alignment: .center),
      trailingGap: 8,
      shortcutStyle: Style(fontSize: 12, color: _ink),
      shortcutGap: 24,
      selectedIcon: const PlatformIcons.desktop().check,
      submenuIcon: const Icon.svg(
        '<svg viewBox="0 0 10 10"><path fill="currentColor" d="M3 1 7 5 3 9Z"/></svg>',
        matchTextDirection: true,
      ),
      submenuOffset: const Offset(-2, 0),
    );
  }

  Style bar({required bool compact}) => Style(
    direction: rtl ? .rtl : .ltr,
    minHeight: compact ? 20 : 24,
    padding: compact ? EdgeInsets.zero : .symmetric(horizontal: 2),
    bgColor: compact ? _tone(0xffffffff, 0xff292929) : _tone(0xfff5f5f5, 0xff2b2b2b),
    gradient: aero ? _vertical(_tone(0xfffafafa, 0xff4b4b4b), _tone(0xffdfdfdf, 0xff353535)) : null,
    border: Border.only(
      borderBottom: BorderSide(borderColor: aero ? _tone(0xff898989, 0xff242424) : _tone(0xffdddddd, 0xff464646)),
    ),
    boxShadow: aero
        ? [BoxShadow(color: _tone(0x99ffffff, 0x25ffffff), offset: const Offset(0, -2), inset: true)]
        : null,
  );

  Style barItem(bool expanded, {required bool compact}) {
    final hover = aero
        ? Style(
            gradient: _vertical(_tone(0xfff4faff, 0xff546e82), _tone(0xffd9ecf7, 0xff49677b)),
            border: Border.all(borderColor: _tone(0xff90b1c6, 0xff6e91ab)),
            boxShadow: _bevel,
          )
        : Style(bgColor: _tone(0xffe5e5e5, 0xff404040));
    final open = aero
        ? Style(
            gradient: _vertical(_tone(0xffe8f3f9, 0xff486579), _tone(0xffc9deeb, 0xff36566d)),
            border: Border.all(borderColor: _tone(0xff5d829d, 0xff6e91ab)),
            boxShadow: _bevel,
          )
        : Style(bgColor: _tone(0xffd6d6d6, 0xff505050));
    return Style(
      minHeight: compact ? 19 : 22,
      lineHeight: compact ? 1.15 : null,
      margin: compact ? EdgeInsets.zero : .symmetric(vertical: 1),
      padding: .symmetric(horizontal: compact ? 5 : 7, vertical: compact ? 1 : 0),
      alignment: .center,
      fontFamily: 'Segoe UI',
      fontSize: 12,
      fontWeight: .w400,
      color: _ink,
      borderRadius: aero ? .circular(2) : null,
      userSelect: .none,
      onHover: expanded ? open : hover,
      onTap: open,
      onFocus: expanded ? open : hover,
      onDisabled: const Style(opacity: .45),
    ).merge(expanded ? open : null);
  }
}

/// 有自定义前缀时也保留可辨识的选中框。
class _CheckFrame extends CustomPainter {
  const _CheckFrame({required this.aero, required this.dark, required this.rtl});

  final bool aero, dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 28 || size.height < 20) return;
    final center = aero ? 15.0 : 18.0;
    final icon = Rect.fromCenter(
      center: Offset(rtl ? size.width - center : center, size.height / 2),
      width: 19,
      height: 19,
    );
    final chip = RRect.fromRectAndRadius(icon, Radius.circular(aero ? 2 : 0));
    final paint = Paint()..color = Color(dark ? 0xff3e596d : 0xffd1e8f8);
    canvas.drawRRect(chip, paint);
    paint.style = PaintingStyle.stroke;
    paint.color = Color(dark ? 0xff7faccb : 0xff779eba);
    canvas.drawRRect(chip, paint);
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_CheckFrame old) => aero != old.aero || dark != old.dark || rtl != old.rtl;
}
