part of 'menu.dart';

enum _MenuSurface { desktop, shell, aero, contrast }

/// Win10 菜单的阴影只在右下角露出两像素，模糊半径不随 DPI 增长。
/// Div 按物理像素缩放阴影时，直接缩放高斯 σ，避免半径转换额外加上半个逻辑像素。
class _MenuShadow extends BoxShadow {
  const _MenuShadow({super.offset = const .new(4, 4), super.spreadRadius = -2, super.blurRadius = 1.2})
    : super(color: const .new(0x7f000000));

  @override
  double get blurSigma => blurRadius;

  @override
  _MenuShadow scale(double factor) =>
      .new(offset: offset * factor, spreadRadius: spreadRadius * factor, blurRadius: blurRadius * factor);
}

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
    } else if (WinComponents.of(context).win7) {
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
  LinearGradient _vertical(Color top, Color bottom) => LinearGradient(angle: 180, colors: [top, bottom]);

  List<BoxShadow> get _bevel => [BoxShadow(color: _tone(0xb3ffffff, 0x2effffff), inset: true, spreadRadius: 2)];

  // Win10 的菜单使用两档位图边长，图标内边距和分隔线则是固定物理像素；
  // 直接把 96 DPI 的整张面板等比放大，175% 下字号相同却会多出数十个像素的留白。
  double get _mark => inline ? 16 : (dpr < 1.5 ? 16 : 25) * _pixel;
  double get _checkWidth => _mark + 6 * _pixel;
  double get _gutter => _mark + 12 * _pixel;

  BoxShadow _rail(double width, Color color, {double bottom = 0}) =>
      .new(color: color, offset: .new(rtl ? -width : width, -bottom), inset: true);

  late final Style _highlight = switch (surface) {
    .contrast => _contrastFocus,
    .shell => .new(bgColor: _tone(0xffffffff, 0xff414141)),
    .desktop => .new(
      bgColor: _tone(0xff91c9f7, 0xff404040),
      boxShadow: dark ? null : [_rail(_gutter, const .new(0xff90c8f6))],
    ),
    .aero => .new(
      gradient: _vertical(_tone(0xfff2f8fc, 0xff52738a), _tone(0xffd8eaf5, 0xff36566d)),
      border: .all(borderColor: _tone(0xff7da2ce, 0xff719bbb)),
      borderRadius: .circular(3),
      boxShadow: _bevel,
    ),
  };

  late final _branch = Style(onSelected: _highlight);
  late final _checked = Style(onSelected: .new(boxShadow: [_rail(_checkWidth, _tone(0xff90c8f6, 0xff3e596d))]));

  /// 展开只高亮分支，勾选只为图标槽着色。Win10 直接复用行的绘制，不因选中增删绘制节点。
  Style? branchStyle(BuildContext context, MenuItem item) {
    if (item.children.isNotEmpty) return _branch;
    if (surface == .desktop && item.selected && !item.disabled) return _checked;
    return null;
  }

  /// 面板底色上连续画出图标栏，组头与分隔线不会把它截断。
  List<BoxShadow> get _panelShadows {
    if (contrast) return const [];
    if (!aero) {
      return [
        const _MenuShadow(),
        if (!dark) ...[
          // 系统菜单的图标栏在末行底部折向另一侧，露出三像素。与左栏同一次绘制。
          _rail(_gutter / _pixel + 3, const .new(0xfff0f0f0), bottom: 6),
          const .new(color: .new(0xfff2f2f2), inset: true, spreadRadius: 3),
        ],
      ];
    }
    return [
      const .new(color: .new(0x52000000), offset: .new(2, 2), blurRadius: 4),
      _rail(32, _tone(0xfffdfdfd, 0xff666666)),
      _rail(31, _tone(0xffbdbdbd, 0xff242424)),
      _rail(30, _tone(0xffeeeeee, 0xff404040)),
      ..._bevel,
    ];
  }

  /// 内核图标走 Div 的 iconColor；外部 Widget 则需要把同一颜色传给 Flutter。
  Widget decorateRow(BuildContext context, MenuItem item, Div row) {
    Widget body = row;
    if (item.leading is Widget && item.leading is! Icon || item.trailing is Widget && item.trailing is! Icon) {
      if (contrast && !item.disabled && row.child is Widget) return _contrastIcons(row, row.child! as Widget);
      final menu = context.widget;
      final disabled = item.disabled ? row.style?.onDisabled?.iconColor : null;
      final color = disabled ?? row.style?.iconColor ?? (menu is Menu ? menu.style.style?.iconColor : null) ?? _ink;
      body = IconTheme.merge(
        data: .new(color: color),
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

  /// 高对比度的焦点行反转底色。把图标主题放在行内，只让有外部图标的行订阅文字色。
  /// 保持分支锚点、事件、焦点与语义都在原来的 Div 上。
  Widget _contrastIcons(Div row, Widget content) => Div(
    key: row.key,
    style: row.style,
    event: row.event,
    semantics: row.semantics,
    focusNode: row.focusNode,
    autofocus: row.autofocus,
    selected: row.selected,
    disabled: row.disabled,
    child: Builder(
      builder: (context) => IconTheme.merge(
        data: .new(color: Div.of(context).textStyle.color ?? _ink),
        child: content,
      ),
    ),
  );

  late final panel = switch (surface) {
    .aero => _aeroPanel(),
    .shell => _shellPanel(),
    .desktop || .contrast => _desktopPanel(),
  };

  /// 原生 EDIT 不绘制 Ctrl+C 等提示，仍保留标题到右侧箭头之间的标准空隙。
  /// 不改动 MenuItem.shortcut，键盘匹配与编辑器的可用性检查继续共用原命令。
  late final selection = MenuStyle(shortcutPolicy: .hidden, trailingGap: panel.minShortcutWidth);

  static const _check = Icon.svg(
    '<svg viewBox="0 0 16 16"><path fill="none" stroke="currentColor" stroke-width="1.45" '
    'd="m3.5 7 3 3 6-6"/></svg>',
  );

  /// Win10 桌面 / 资源管理器的右键菜单：不画 Win32 图标轨道和蓝色勾选底板。
  /// 外框内固定空出三个物理像素；其余按系统文件视图的绘制单位缩放。
  /// 96 / 168 DPI 的命令高 23 / 39、标题起点 35 / 59、分隔线起点 11 / 17。
  MenuStyle _shellPanel() {
    final p = _pixel;
    double snap(double n) => (n * dpr).round() * p;
    final frame = 3 * p;
    final edge = snap(8);
    final icon = snap(16);
    final inset = snap(3);
    final rule = snap(7);
    return .new(
      style: .new(
        direction: rtl ? .rtl : .ltr,
        options: _frame,
        minWidth: inline ? 208 : null,
        padding: .symmetric(horizontal: frame, vertical: frame + snap(2)),
        bgColor: _tone(0xffeeeeee, 0xff2b2b2b),
        border: .all(borderColor: _tone(0xffa0a0a0, 0xff555555)),
        boxShadow: const [_MenuShadow()],
        color: _ink,
        iconColor: _ink,
        fontFamily: 'Microsoft YaHei UI',
        fontSize: 12,
        fontWeight: .w400,
        // GDI 将单词的字距取整；只补偿英文单词之间的空白，避免把中文标题整体拉宽。
        wordSpacing: p / 4,
        lineHeight: 1.25,
        userSelect: .none,
      ),
      itemStyle: .new(
        options: const .new(pixelSnap: true),
        minHeight: inline ? 32 : icon + 2 * inset + p,
        alignment: AlignmentDirectional.centerStart,
        padding: EdgeInsetsDirectional.only(start: edge, end: snap(4)),
        onFocus: _highlight,
        onTap: _highlight,
        onDisabled: .new(color: _disabled, iconColor: _disabled),
      ),
      groupStyle: .new(
        padding: EdgeInsetsDirectional.fromSTEB(edge * 2 + icon, 4, edge, 2),
        color: _tone(0xff545454, 0xffc8c8c8),
        fontWeight: .w600,
      ),
      dividerStyle: .new(
        options: const .new(pixelSnap: true),
        height: p,
        margin: .fromLTRB(edge, inset, edge, rule - inset - p),
        bgColor: _tone(0xff919191, 0xff505050),
      ),
      leadingPolicy: .always,
      // 图标所在的奇数高命令行，余下的一像素在下侧。小图标也以同一块位图区域居中。
      leadingStyle: .new(
        options: const .new(pixelSnap: true),
        width: icon,
        height: icon + p,
        padding: .only(bottom: p),
        iconSize: icon,
        alignment: .center,
      ),
      leadingGap: edge,
      trailingPolicy: .always,
      trailingStyle: .new(options: const .new(pixelSnap: true), width: icon, iconSize: icon, alignment: .center),
      trailingGap: snap(4),
      // 即使没有快捷键，标题与展开箭头之间也有固定留白。窄屏由菜单布局优先收窄这列。
      shortcutPolicy: .always,
      // 外壳在整列宽度中计入描边，给 Skia 的小数字宽保留半个物理像素的舍入余量。
      minShortcutWidth: 53 - 1.5 * p,
      shortcutGap: snap(20),
      selectedIcon: const Icon.svg(
        '<svg viewBox="0 0 16 16"><path fill="none" stroke="currentColor" stroke-width="1.5" '
        'd="M1 7.5 4.5 11 11 4"/></svg>',
        matchTextDirection: true,
      ),
      submenuIcon: dpr < 1.5
          ? const Icon.svg(
              '<svg viewBox="0 0 16 16"><path fill="none" stroke="currentColor" stroke-width="1" '
              'd="M4.5 .2 10.8 6.5 4.5 12.8"/></svg>',
              matchTextDirection: true,
            )
          : const Icon.svg(
              '<svg viewBox="0 0 28 28"><path fill="none" stroke="currentColor" stroke-width="1.4" '
              'd="M8.3 1.5 19.3 12.5 8.3 23.5"/></svg>',
              matchTextDirection: true,
            ),
      submenuOffset: .new(-2 * p, 0),
    );
  }

  static const _triangle = Icon.svg(
    '<svg viewBox="0 0 10 10"><path fill="currentColor" d="M3 1 7 5 3 9Z"/></svg>',
    matchTextDirection: true,
  );

  /// 与 Win32 的列模型对齐：图标、标题、右对齐快捷键、箭头。
  /// 即使某一层没有快捷键或子菜单，右侧也不能随内容坍缩。
  MenuStyle _desktopPanel() {
    final p = _pixel;
    final inset = 3 * p;
    final arrow = inline ? 10.0 : (dpr < 1.5 ? 9 : 14) * p;
    final gap = inline ? 16.0 : (18 + (16 * dpr).round()) * p;
    final fill = contrast ? _tone(0xffffffff, 0xff000000) : _tone(0xfff2f2f2, 0xff2b2b2b);
    final minimum = (15.5 * dpr).round() * p + 2 * p;
    return .new(
      style: .new(
        direction: rtl ? .rtl : .ltr,
        options: _frame,
        minWidth: inline ? 208 : null,
        padding: .all(inset),
        bgColor: fill,
        border: .all(borderColor: contrast ? _ink : _tone(0xffcccccc, 0xff535353)),
        boxShadow: _panelShadows,
        color: _ink,
        iconColor: contrast ? _ink : _tone(0xff333333, 0xfff0f0f0),
        fontFamily: 'Microsoft YaHei UI',
        fontSize: 12,
        fontWeight: .w400,
        lineHeight: 1.25,
        userSelect: .none,
      ),
      itemStyle: .new(
        options: const .new(pixelSnap: true),
        minHeight: inline ? 32 : (_checkWidth < minimum ? minimum : _checkWidth),
        alignment: AlignmentDirectional.centerStart,
        // 单行字心与原生菜单一样略靠上，避免小字号的半像素基线落到下一行像素。
        padding: EdgeInsetsDirectional.fromSTEB(inset, p / 2, 5 * p, p * 1.5),
        onFocus: _highlight,
        onTap: _highlight,
        onDisabled: .new(color: _disabled, iconColor: _tone(0xffa3a3a3, 0xff909090)),
      ),
      groupStyle: .new(
        padding: EdgeInsetsDirectional.fromSTEB(_gutter + 4 * p, 4, 8, 2),
        color: contrast ? _ink : _tone(0xff545454, 0xffc8c8c8),
        fontWeight: .w600,
      ),
      dividerStyle: .new(
        options: const .new(pixelSnap: true),
        height: p,
        margin: EdgeInsetsDirectional.fromSTEB(_gutter, inset, 0, inset),
        bgColor: contrast ? _ink : _tone(0xffd7d7d7, 0xff505050),
      ),
      leadingPolicy: .always,
      leadingStyle: .new(options: const .new(pixelSnap: true), width: _mark, iconSize: _mark, alignment: .center),
      leadingGap: 13 * p,
      trailingPolicy: .always,
      trailingStyle: .new(
        options: const .new(pixelSnap: true),
        width: arrow + 4 * p,
        iconSize: arrow,
        alignment: .center,
      ),
      shortcutPolicy: .always,
      minShortcutWidth: gap,
      shortcutGap: gap,
      // 微软雅黑 UI 的 GDI 字宽随字号独立取整。只调整实测档位的快捷键字距；
      // 不挪动标题、空白槽位或箭头，仍随行继承禁用色和高对比度反色。
      shortcutStyle: inline
          ? null
          : switch (dpr) {
              1 => const .new(letterSpacing: -.12, opacity: 1),
              1.5 => const .new(letterSpacing: -.06, opacity: 1),
              1.75 => const .new(letterSpacing: .05, opacity: 1),
              2 => const .new(letterSpacing: -.04, opacity: 1),
              _ => null,
            },
      selectedIcon: _check,
      submenuIcon: dpr < 1.5 || inline
          ? const Icon.svg(
              '<svg viewBox="0 0 9 9"><path fill="none" stroke="currentColor" stroke-width="1.1" d="M3 1 6.5 4.5 3 8"/></svg>',
              matchTextDirection: true,
            )
          : const Icon.svg(
              '<svg viewBox="0 0 14 14"><path fill="none" stroke="currentColor" stroke-width="1.1" d="M4.5 2 9.5 7 4.5 12"/></svg>',
              matchTextDirection: true,
            ),
      submenuOffset: .new(-2 * p, 0),
    );
  }

  MenuStyle _aeroPanel() {
    final fill = _tone(0xfff7f7f7, 0xff4b4b4b);
    return .new(
      style: .new(
        direction: rtl ? .rtl : .ltr,
        minWidth: inline ? 208 : _minimum,
        padding: const .all(3),
        bgColor: fill,
        gradient: _vertical(fill, _tone(0xffe5e5e5, 0xff353535)),
        border: .all(borderColor: _tone(0xff707070, 0xff777777)),
        boxShadow: _panelShadows,
        color: _ink,
        iconColor: _ink,
        fontFamily: 'Segoe UI',
        fontWeight: .w400,
        fontSize: 12,
        userSelect: .none,
      ),
      itemStyle: .new(
        minHeight: inline ? 32 : 22,
        alignment: AlignmentDirectional.centerStart,
        padding: const .symmetric(horizontal: 7),
        onFocus: _highlight,
        onTap: .new(
          gradient: _vertical(_tone(0xffc6ddea, 0xff31485a), _tone(0xffd9ebf7, 0xff3f6378)),
          borderRadius: .circular(3),
          border: .all(borderColor: _tone(0xff5d829d, 0xff7497b0)),
        ),
        onDisabled: const .new(opacity: .45),
      ),
      groupStyle: .new(
        padding: const EdgeInsetsDirectional.fromSTEB(34, 4, 8, 2),
        color: _tone(0xff545454, 0xffc8c8c8),
        fontWeight: .w600,
      ),
      dividerStyle: .new(
        height: 2,
        margin: const EdgeInsetsDirectional.fromSTEB(29, 2, 4, 2),
        bgColor: _tone(0xffffffff, 0xff666666),
        border: .only(borderTop: .new(borderColor: _tone(0xffa0a0a0, 0xff242424))),
      ),
      leadingPolicy: .always,
      leadingStyle: const .new(width: 16, iconSize: 16, alignment: .center),
      leadingGap: 11,
      trailingStyle: const .new(width: 12, iconSize: 10, alignment: .center),
      trailingGap: 8,
      shortcutStyle: .new(fontSize: 12, color: _ink),
      shortcutGap: 24,
      selectedIcon: const PlatformIcons.desktop().check,
      submenuIcon: _triangle,
      submenuOffset: const .new(-2, 0),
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
      options: aero ? null : const .new(pixelSnap: true),
      direction: rtl ? .rtl : .ltr,
      minHeight: aero ? (compact ? 20 : 24) : height + pixel,
      padding: aero ? (compact ? EdgeInsets.zero : .symmetric(horizontal: 2)) : .only(bottom: pixel),
      bgColor: contrast ? _tone(0xffffffff, 0xff000000) : _tone(0xffffffff, 0xff292929),
      gradient: aero ? _vertical(_tone(0xfffafafa, 0xff4b4b4b), _tone(0xffdfdfdf, 0xff353535)) : null,
      border: aero ? .only(borderBottom: .new(borderColor: _tone(0xff898989, 0xff242424))) : null,
      // 底线在标题下面画。用外层边框会反过来盖住高亮框的下沿。
      boxShadow: <BoxShadow>[
        if (aero)
          .new(color: _tone(0x99ffffff, 0x25ffffff), offset: const .new(0, -2), inset: true)
        else
          .new(color: bottom, offset: .new(0, contrast ? -pixel : -2 * pixel), inset: true),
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
      options: aero ? null : const .new(pixelSnap: true),
      widthFactor: 1,
      heightFactor: 1,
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

/// Aero 的勾选底板保留细描边和小圆角。
class _AeroCheckFrame extends CustomPainter {
  const _AeroCheckFrame({required this.dark, required this.rtl});

  final bool dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 28 || size.height < 20) return;
    const center = 15.0;
    final icon = Rect.fromCenter(
      center: Offset(rtl ? size.width - center : center, size.height / 2),
      width: 19,
      height: 19,
    );
    final chip = RRect.fromRectAndRadius(icon, const .circular(2));
    final paint = Paint()..color = Color(dark ? 0xff3e596d : 0xffd1e8f8);
    canvas.drawRRect(chip, paint);
    paint.style = PaintingStyle.stroke;
    paint.color = Color(dark ? 0xff7faccb : 0xff779eba);
    canvas.drawRRect(chip, paint);
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_AeroCheckFrame old) => dark != old.dark || rtl != old.rtl;
}
