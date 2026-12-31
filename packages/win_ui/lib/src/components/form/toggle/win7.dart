part of 'index.dart';

/// Aero 选择标记和带斜面的矩形开关。
extension on _Face {
  Widget _win7Option(bool? checked, bool radio, bool down, bool hot) {
    final active = checked != false;
    final border = active || hot || down ? skin.stroke : Color(skin.dark ? 0xffb3b3b3 : 0xff707070);
    final paper = active && !radio || hot || down ? Color(skin.dark ? 0xff3b607c : 0xffd8efff) : skin.paper;
    final bottom = Color.lerp(paper, const .new(0xff000000), down ? .18 : .08)!;
    return _mark(
      checked,
      radio,
      .new(
        width: 13,
        height: 13,
        alignment: .center,
        borderRadius: .circular(radio ? 10 : 2),
        border: .all(borderColor: border),
        bgColor: down ? bottom : paper,
        gradient: LinearGradient(angle: 180, colors: down ? [bottom, paper] : [paper, bottom]),
        boxShadow: skin.relief(pressed: down),
      ),
      skin.accent,
      skin.ink,
    );
  }

  _SwitchFace _win7Switch(_TrackState state) {
    final fill = state.on ? skin.accent : Color(skin.dark ? 0xff525252 : 0xff767676);
    return (
      track: .new(
        width: _width,
        height: 24,
        padding: .symmetric(horizontal: _inset),
        bgColor: fill,
        borderRadius: .circular(3),
        border: .all(borderColor: state.hover ? skin.ink : skin.edge),
        gradient: LinearGradient(angle: 180, colors: [fill, Color.lerp(fill, skin.paper, .4)!]),
        boxShadow: skin.relief(pressed: true),
        transition: state.motion ? ControlSkin.transition : null,
        opacity: state.loading ? .6 : 1,
        cursor: state.loading ? SystemMouseCursors.progress : null,
      ),
      thumb: .new(
        width: _thumb,
        height: 14,
        bgColor: const .new(0xffffffff),
        borderRadius: .circular(2),
        border: const .all(borderColor: .new(0xff707070)),
        gradient: const LinearGradient(angle: 180, colors: [.new(0xffffffff), .new(0xffdadada)]),
      ),
    );
  }
}
