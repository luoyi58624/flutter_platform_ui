part of 'index.dart';

extension on WinButtonState {
  /// 应用样式只在悬停时强调轮廓，按下时改变明度，不改变外框尺寸。
  Style _modern(ControlSkin s) {
    final fill = _primary ? s.accent : Color(s.dark ? 0xff555555 : 0xffcccccc);
    final ink = _primary ? s.onAccent : s.ink;
    final pressed = Color.lerp(fill, _primary ? _awayFrom(ink) : s.ink, .16)!;
    return .new(
      bgColor: fill,
      color: ink,
      iconColor: ink,
      border: .all(borderColor: fill, borderWidth: 2),
      onHover: .new(border: .all(borderColor: s.muted, borderWidth: 2)),
      onTap: .new(
        bgColor: pressed,
        border: const .all(borderColor: .new(0x00000000), borderWidth: 2),
      ),
      onDisabled: .new(
        bgColor: .new(s.dark ? 0xff3c3c3c : 0xffe5e5e5),
        border: const .all(borderColor: .new(0x00000000), borderWidth: 2),
      ),
    );
  }

  // 主按钮按压时向文字相反的明度变化，中等明度的自定义强调色也能保留对比度。
  Color _awayFrom(Color foreground) =>
      foreground == const Color(0xffffffff) ? const .new(0xff000000) : const .new(0xffffffff);

  Style _flat(ControlSkin s) {
    final ink = s.dark ? s.muted : const Color(0xff838383);
    final disabled = s.pushSurface.onDisabled!.copyWith(color: ink, iconColor: ink);
    if (!_primary) {
      // 普通按钮收到焦点时是双像素默认框；鼠标落在按钮上时仍以悬停和按下外观为准。
      return s.pushSurface.copyWith(
        transition: ControlSkin.transition,
        onFocus: Style(
          border: .all(borderColor: s.hotEdge, borderWidth: 2),
          onHover: s.pushSurface.onHover,
          onTap: s.pushed,
        ),
        onFocusVisible: Style(
          outline: .new(outlineColor: s.controlInk, outlineStyle: .dotted, outlineWidth: 1, outlineOffset: -4),
        ),
        onDisabled: disabled,
      );
    }
    // 显式 _primary 是应用强调色，不与窗口默认按钮混为一谈。
    final target = _awayFrom(s.onAccent);
    return .new(
      options: ControlSkin.nativeEdges,
      bgColor: s.accent,
      color: s.onAccent,
      iconColor: s.onAccent,
      border: .all(borderColor: s.accent),
      transition: ControlSkin.transition,
      onHover: .new(
        bgColor: Color.lerp(s.accent, target, .1),
        border: .all(borderColor: s.stroke),
      ),
      onTap: .new(
        bgColor: Color.lerp(s.accent, target, .2),
        border: .all(borderColor: s.downEdge),
      ),
      onDisabled: disabled,
    );
  }
}
