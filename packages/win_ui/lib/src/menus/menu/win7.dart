part of 'index.dart';

/// Win7 菜单面板、图标槽及菜单栏。
extension on _MenuSkin {
  LinearGradient _vertical(Color top, Color bottom) => LinearGradient(angle: 180, colors: [top, bottom]);

  List<BoxShadow> get _bevel => [BoxShadow(color: _tone(0xb3ffffff, 0x2effffff), inset: true, spreadRadius: 2)];
  Style get _win7Highlight => .new(
    gradient: _vertical(_tone(0xfff2f8fc, 0xff52738a), _tone(0xffd8eaf5, 0xff36566d)),
    border: .all(borderColor: _tone(0xff7da2ce, 0xff719bbb)),
    borderRadius: .circular(3),
    boxShadow: _bevel,
  );
  List<BoxShadow> get _win7Shadows => [
    const .new(color: .new(0x52000000), offset: .new(2, 2), blurRadius: 4),
    _rail(32, _tone(0xfffdfdfd, 0xff666666)),
    _rail(31, _tone(0xffbdbdbd, 0xff242424)),
    _rail(30, _tone(0xffeeeeee, 0xff404040)),
    ..._bevel,
  ];
  static const _triangle = Icon.svg(
    '<svg viewBox="0 0 10 10"><path fill="currentColor" d="M3 1 7 5 3 9Z"/></svg>',
    matchTextDirection: true,
  );
  MenuStyle _aeroPanel() {
    final fill = _tone(0xfff7f7f7, 0xff4b4b4b);
    return .new(
      style: .new(
        direction: rtl ? .rtl : .ltr,
        minWidth: inline ? 208 : _MenuSkin._minimum,
        padding: const .all(3),
        bgColor: fill,
        gradient: _vertical(fill, _tone(0xffe5e5e5, 0xff353535)),
        border: .all(borderColor: _tone(0xff707070, 0xff777777)),
        boxShadow: _win7Shadows,
        color: _ink,
        iconColor: _ink,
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

  _BarStyle _win7Bar(bool compact) {
    final surface = Style(
      direction: rtl ? .rtl : .ltr,
      minHeight: compact ? 20 : 24,
      padding: compact ? .zero : .symmetric(horizontal: 2),
      bgColor: _tone(0xffffffff, 0xff292929),
      gradient: _vertical(_tone(0xfffafafa, 0xff4b4b4b), _tone(0xffdfdfdf, 0xff353535)),
      border: .only(borderBottom: .new(borderColor: _tone(0xff898989, 0xff242424))),
      boxShadow: <BoxShadow>[.new(color: _tone(0x99ffffff, 0x25ffffff), offset: const .new(0, -2), inset: true)],
    );
    final hover = Style(
      gradient: _vertical(_tone(0xfff4faff, 0xff546e82), _tone(0xffd9ecf7, 0xff49677b)),
      border: .all(borderColor: _tone(0xff90b1c6, 0xff6e91ab)),
      boxShadow: _bevel,
    );
    final open = Style(
      gradient: _vertical(_tone(0xffe8f3f9, 0xff486579), _tone(0xffc9deeb, 0xff36566d)),
      border: .all(borderColor: _tone(0xff5d829d, 0xff6e91ab)),
      boxShadow: _bevel,
    );

    return _bar(
      surface,
      .new(
        widthFactor: 1,
        heightFactor: 1,
        minHeight: compact ? 19 : 22,
        lineHeight: compact ? 1.15 : 1.25,
        margin: compact ? .zero : .symmetric(vertical: 1),
        padding: .symmetric(horizontal: compact ? 5 : 7, vertical: compact ? 1 : 0),
        alignment: .center,
        fontSize: 12,
        fontWeight: .w400,
        color: _ink,
        borderRadius: .circular(2),
        onDisabled: const .new(opacity: .45),
      ),
      hover,
      open,
    );
  }
}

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
