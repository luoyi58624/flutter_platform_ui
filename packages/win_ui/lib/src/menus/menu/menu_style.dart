part of 'index.dart';

enum _MenuSurface { desktop, shell, aero, contrast }

/// 四种入口共享面板与菜单栏外观。不缓存上下文、业务样式或菜单项。
class _MenuSkin {
  _MenuSkin._(this.surface, this.dark, this.rtl, this.inline, this.dpr);

  // 每种外观只保留最近一次屏幕密度。拖动窗口跨显示器时替换，不积累任意缩放比例。
  static final _recent = <(_MenuSurface, bool, bool, bool), _MenuSkin>{};

  factory _MenuSkin(BuildContext context, {EdgeInsets? viewportPadding, bool shell = false}) {
    final inline = viewportPadding != null && _needsReturnRow(context, viewportPadding);
    final _MenuSurface surface;
    if (MediaQuery.maybeHighContrastOf(context) ?? false) {
      surface = .contrast;
    } else if ((Div.of(context).getVar<bool>(#win7) ?? (Components.instance as WinComponents).win7)) {
      surface = .aero;
    } else {
      surface = shell ? .shell : .desktop;
    }
    final dark = ThemeModeProvider.isDark(context);
    final rtl = Directionality.of(context) == .rtl;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final key = (surface, dark, rtl, inline);
    final skin = _recent[key];
    if (skin != null && skin.dpr == dpr) return skin;
    return _recent[key] = _MenuSkin._(surface, dark, rtl, inline, dpr);
  }

  final _MenuSurface surface;
  final bool dark, rtl, inline;
  final double dpr;
  bool get aero => surface == .aero;
  bool get contrast => surface == .contrast;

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
  static const _frame = StyleOptions(pixelSnap: true, physicalPixels: true);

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
  BoxShadow _rail(double width, Color color, {double bottom = 0}) =>
      .new(color: color, offset: .new(rtl ? -width : width, -bottom), inset: true);

  late final Style _highlight = switch (surface) {
    .contrast => _contrastFocus,
    .shell || .desktop => _win10Highlight,
    .aero => _win7Highlight,
  };

  late final _branch = Style(onSelected: _highlight);
  late final _checked = Style(onSelected: .new(boxShadow: [_rail(_checkWidth, _tone(0xff90c8f6, 0xff3e596d))]));

  /// 展开只高亮分支，勾选只为图标槽着色。Win10 直接复用行的绘制，不因选中增删绘制节点。
  Style? branchStyle(BuildContext context, MenuItem item) {
    if (item.children.isNotEmpty) return _branch;
    if (surface == .desktop && item.selected && !item.disabled) return _checked;
    return null;
  }

  /// 自绘图标也使用菜单的图标色。高对比选中行的前景会随焦点改变，应读当前行而非固定颜色。
  Widget decorateRow(BuildContext context, MenuItem item, Div row) {
    Widget body = row;
    if ((!contrast || item.disabled) &&
        (item.leading is Widget && item.leading is! Icon || item.trailing is Widget && item.trailing is! Icon)) {
      final menu = context.widget;
      final disabled = item.disabled ? row.style?.onDisabled?.iconColor : null;
      final color = disabled ?? row.style?.iconColor ?? (menu is Menu ? menu.style.style?.iconColor : null) ?? _ink;
      body = Div(
        style: .new(vars: {WinIcon: color}),
        child: row,
      );
    }
    return aero && item.selected
        ? CustomPaint(
            painter: _AeroCheckFrame(dark: dark, rtl: rtl),
            child: body,
          )
        : body;
  }

  late final panel = switch (surface) {
    .aero => _aeroPanel(),
    .shell => _shellPanel(),
    .desktop || .contrast => _desktopPanel(),
  };

  /// 原生 EDIT 不绘制 Ctrl+C 等提示，仍保留标题到右侧箭头之间的标准空隙。
  /// 不改动 MenuItem.shortcut，键盘匹配与编辑器的可用性检查继续共用原命令。
  late final selection = MenuStyle(shortcutPolicy: .hidden, trailingGap: panel.minShortcutWidth);

  late final _compactBar = _buildBar(compact: true);
  late final _regularBar = _buildBar(compact: false);

  _BarStyle bar({required bool compact}) => compact ? _compactBar : _regularBar;

  _BarStyle _buildBar({required bool compact}) => aero ? _win7Bar(compact) : _win10Bar(compact);

  // 共享菜单栏的状态组合，避免焦点变体盖住按压和展开样式。
  _BarStyle _bar(Style surface, Style item, Style hover, Style open) {
    final normal = item.merge(
      Style(
        userSelect: .none,
        onHover: hover,
        onTap: open,
        // 按下时 Div 会同时获得焦点；普通 onFocus 会盖掉按压边框，松开后还会留下假悬停。
        onFocusVisible: hover.copyWith(onTap: open),
      ),
    );
    return (surface: surface, normal: normal, open: normal.copyWith(onHover: open, onFocusVisible: open).merge(open));
  }
}

typedef _BarStyle = ({Style surface, Style normal, Style open});
