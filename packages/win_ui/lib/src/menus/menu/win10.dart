part of 'index.dart';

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

/// Win10 的桌面菜单、资源管理器菜单与高对比度样式。
extension on _MenuSkin {
  // Win10 的菜单使用两档位图边长，图标内边距和分隔线则是固定物理像素；
  // 直接把 96 DPI 的整张面板等比放大，175% 下字号相同却会多出数十个像素的留白。
  double get _mark => inline ? 16 : (dpr < 1.5 ? 16 : 25) * _pixel;
  double get _checkWidth => _mark + 6 * _pixel;
  double get _gutter => _mark + 12 * _pixel;

  Style get _win10Highlight => surface == .shell
      ? .new(bgColor: _tone(0xffffffff, 0xff414141))
      : .new(bgColor: _tone(0xff91c9f7, 0xff404040), boxShadow: dark ? null : [_rail(_gutter, const .new(0xff90c8f6))]);

  /// 面板底色上连续画出图标栏，组头与分隔线不会把它截断。
  List<BoxShadow> get _panelShadows {
    if (contrast) return const [];
    return [
      const _MenuShadow(),
      if (!dark) ...[
        // 系统菜单的图标栏在末行底部折向另一侧，露出三像素。与左栏同一次绘制。
        _rail(_gutter / _pixel + 3, const .new(0xfff0f0f0), bottom: 6),
        const .new(color: .new(0xfff2f2f2), inset: true, spreadRadius: 3),
      ],
    ];
  }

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
        options: _MenuSkin._frame,
        minWidth: inline ? 208 : null,
        padding: .symmetric(horizontal: frame, vertical: frame + snap(2)),
        bgColor: _tone(0xffeeeeee, 0xff2b2b2b),
        border: .all(borderColor: _tone(0xffa0a0a0, 0xff555555)),
        boxShadow: const [_MenuShadow()],
        color: _ink,
        iconColor: _ink,
        fontSize: 12,
        fontWeight: .w400,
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
        options: _MenuSkin._frame,
        minWidth: inline ? 208 : null,
        padding: .all(inset),
        bgColor: fill,
        border: .all(borderColor: contrast ? _ink : _tone(0xffcccccc, 0xff535353)),
        boxShadow: _panelShadows,
        color: _ink,
        iconColor: contrast ? _ink : _tone(0xff333333, 0xfff0f0f0),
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

  _BarStyle _win10Bar(bool compact) {
    final pixel = _pixel;
    final height = compact ? (19 * dpr).round() * pixel : 24 - pixel;
    final bottom = contrast ? _ink : _tone(0xfff2f2f2, 0xff464646);
    final surface = Style(
      options: const .new(pixelSnap: true),
      direction: rtl ? .rtl : .ltr,
      minHeight: height + pixel,
      padding: .only(bottom: pixel),
      bgColor: contrast ? _tone(0xffffffff, 0xff000000) : _tone(0xffffffff, 0xff292929),
      // 底线在标题下面画。用外层边框会反过来盖住高亮框的下沿。
      boxShadow: <BoxShadow>[.new(color: bottom, offset: .new(0, contrast ? -pixel : -2 * pixel), inset: true)],
    );
    final Style hover;
    final Style open;
    if (contrast) {
      hover = open = _contrastFocus;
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

    return _bar(
      surface,
      .new(
        options: const .new(pixelSnap: true),
        widthFactor: 1,
        heightFactor: 1,
        minHeight: height,
        lineHeight: 1.25,
        margin: .zero,
        padding: .symmetric(horizontal: 7 * pixel),
        alignment: .center,
        fontSize: 12,
        fontWeight: .w400,
        color: _ink,
        onDisabled: .new(color: _disabled, iconColor: _disabled),
      ),
      hover,
      open,
    );
  }
}
