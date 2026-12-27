part of 'menu.dart';

/// 四种入口共享面板与菜单栏外观。不缓存上下文、业务样式或菜单项。
class _MenuSkin {
  _MenuSkin._(this.aero, this.dark, this.rtl, this.inline, this.contrast, this.dpr);

  // 每种外观只保留最近一次屏幕密度。拖动窗口跨显示器时替换，不积累任意缩放比例。
  static final _recent = <(bool, bool, bool, bool, bool), _MenuSkin>{};

  factory _MenuSkin(BuildContext context, {EdgeInsets? viewportPadding}) {
    final inline = viewportPadding != null && _needsReturnRow(context, viewportPadding);
    final contrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final aero = !contrast && WinComponents.of(context).win7;
    final dark = ThemeModeProvider.isDark(context);
    final rtl = Directionality.of(context) == .rtl;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final key = (aero, dark, rtl, inline, contrast);
    final skin = _recent[key];
    if (skin != null && skin.dpr == dpr) return skin;
    return _recent[key] = _MenuSkin._(aero, dark, rtl, inline, contrast, dpr);
  }

  final bool aero;
  final bool dark, rtl;
  final bool inline;
  final bool contrast;
  final double dpr;

  /// Win32 的描边和菜单文字左右各 7 像素的余量是物理像素，字号和行高才跟着 DPI 走。
  double get _pixel => 1 / dpr;

  /// 两列最窄面板也无法并排时使用核心菜单的返回首行，避免子孙浮层完全盖住父命令。
  /// 只按可用窗口和字体计算，不依赖根菜单当前宽度，以免切换模式后反复触发布局。
  static bool _needsReturnRow(BuildContext context, EdgeInsets padding) {
    final media = MediaQuery.maybeOf(context);
    if (media == null || media.size.isEmpty) return false;
    final available = PopupGeometry.viewport(media.size, media).width - padding.horizontal;
    final scale = media.textScaler.scale(12) / 12;
    return available <= 2 * _minimum * (scale < 1 ? 1 : scale);
  }

  static const _minimum = 160.0;

  /// 行内返回图标与级联箭头一样使用本地矢量，并跟随 RTL 方向。
  static const backIcon = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="M7 3 2 8l5 5M2 8h12" fill="none" stroke="currentColor" '
    'stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    matchTextDirection: true,
  );

  Color _tone(int light, int night) => Color(dark ? night : light);

  Color get _ink => _tone(0xff000000, contrast ? 0xffffffff : 0xfff0f0f0);
  Color get _disabled => _tone(0xff6d6d6d, 0xffa6a6a6);

  late final _contrastFocus = Style(
    bgColor: _tone(0xff000000, 0xffffff00),
    color: _tone(0xffffffff, 0xff000000),
    iconColor: _tone(0xffffffff, 0xff000000),
  );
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

  late final panel = _buildPanel();

  MenuStyle _buildPanel() {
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

  late final _compactBar = _buildBar(compact: true);
  late final _regularBar = _buildBar(compact: false);

  _BarStyle bar({required bool compact}) => compact ? _compactBar : _regularBar;

  /// 菜单栏的热区只有一条细边；展开时使用比悬停深一级的蓝色，不套用面板行的实色高亮。
  _BarStyle _buildBar({required bool compact}) {
    final pixel = _pixel;
    final height = compact ? (19 * dpr).round() * pixel : 24 - pixel;
    final bottom = contrast ? _ink : _tone(0xfff2f2f2, 0xff464646);
    final surface = Style(
      direction: rtl ? .rtl : .ltr,
      minHeight: aero ? (compact ? 20 : 24) : height + pixel,
      padding: aero ? (compact ? EdgeInsets.zero : .symmetric(horizontal: 2)) : .only(bottom: pixel),
      bgColor: contrast ? _tone(0xffffffff, 0xff000000) : _tone(0xffffffff, 0xff292929),
      gradient: aero ? _vertical(_tone(0xfffafafa, 0xff4b4b4b), _tone(0xffdfdfdf, 0xff353535)) : null,
      border: aero ? .only(borderBottom: .new(borderColor: _tone(0xff898989, 0xff242424))) : null,
      // 底线在标题下面画。用外层边框会反过来盖住高亮框的下沿。
      boxShadow: [
        if (aero)
          BoxShadow(color: _tone(0x99ffffff, 0x25ffffff), offset: const .new(0, -2), inset: true)
        else
          BoxShadow(color: bottom, offset: .new(0, contrast ? -pixel : -2 * pixel), inset: true),
      ],
    );
    final Style hover;
    final Style open;
    if (contrast) {
      hover = open = _contrastFocus;
    } else if (aero) {
      hover = .new(
        gradient: _vertical(_tone(0xfff4faff, 0xff546e82), _tone(0xffd9ecf7, 0xff49677b)),
        border: .all(borderColor: _tone(0xff90b1c6, 0xff6e91ab)),
        boxShadow: _bevel,
      );
      open = .new(
        gradient: _vertical(_tone(0xffe8f3f9, 0xff486579), _tone(0xffc9deeb, 0xff36566d)),
        border: .all(borderColor: _tone(0xff5d829d, 0xff6e91ab)),
        boxShadow: _bevel,
      );
    } else {
      Border frame(Color color, Color bottom) {
        final side = BorderSide(borderWidth: pixel, borderColor: color);
        return .only(
          borderLeft: side,
          borderTop: side,
          borderRight: side,
          borderBottom: .new(borderWidth: pixel, borderColor: bottom),
        );
      }

      hover = .new(
        bgColor: _tone(0xffe5f3ff, 0xff404040),
        border: frame(_tone(0xffcce8ff, 0xff535353), _tone(0xffc2def5, 0xff535353)),
      );
      open = .new(
        bgColor: _tone(0xffcce8ff, 0xff505050),
        border: frame(_tone(0xff99d1ff, 0xff676767), _tone(0xff91c9f7, 0xff676767)),
      );
    }
    final normal = Style(
      minHeight: aero ? (compact ? 19 : 22) : height,
      lineHeight: aero && compact ? 1.15 : 1.25,
      margin: aero && !compact ? .symmetric(vertical: 1) : EdgeInsets.zero,
      padding: aero
          ? .symmetric(horizontal: compact ? 5 : 7, vertical: compact ? 1 : 0)
          : .symmetric(horizontal: 7 * pixel),
      alignment: .center,
      fontFamily: aero ? 'Segoe UI' : 'Microsoft YaHei UI',
      fontSize: 12,
      fontWeight: .w400,
      color: _ink,
      borderRadius: aero ? .circular(2) : null,
      userSelect: .none,
      onHover: hover,
      onTap: open,
      // 按下时 Div 会同时获得焦点；普通 onFocus 会盖掉按压边框，松开后还会留下假悬停。
      onFocusVisible: hover.copyWith(onTap: open),
      onDisabled: aero ? const .new(opacity: .45) : .new(color: _disabled, iconColor: _disabled),
    );
    return (surface: surface, normal: normal, open: normal.copyWith(onHover: open, onFocusVisible: open).merge(open));
  }
}

typedef _BarStyle = ({Style surface, Style normal, Style open});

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
