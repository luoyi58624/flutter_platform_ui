part of 'index.dart';

extension on WinButtonState {
  /// 上半段反光、下半段微暗，按压后翻转内缘高光。边框变化不影响内容布局。
  Style _aero(ControlSkin s) {
    LinearGradient gloss(int top, int upper, int lower, int bottom) => .new(
      angle: 180,
      stops: const [0, .49, .51, 1],
      colors: .unmodifiable(<Color>[.new(top), .new(upper), .new(lower), .new(bottom)]),
    );
    final raised = s.dark
        ? gloss(0xff626262, 0xff525252, 0xff474747, 0xff3a3a3a)
        : _primary
        ? gloss(0xfffbfdff, 0xfff0f8fd, 0xffdcecf6, 0xffd2eafa)
        : gloss(0xfff8f8f8, 0xffededed, 0xffdddddd, 0xffcfcfcf);
    return .new(
      borderRadius: .circular(3),
      border: .all(borderColor: _primary ? s.stroke : s.edge),
      color: s.ink,
      iconColor: s.ink,
      gradient: raised,
      boxShadow: s.relief(),
      onHover: .new(
        border: .all(borderColor: s.stroke),
        gradient: s.dark
            ? gloss(0xff47647a, 0xff3e5a70, 0xff324d64, 0xff2d485e)
            : gloss(0xfff1f9ff, 0xffe0f1fd, 0xffcce8fc, 0xffbce3ff),
      ),
      onTap: .new(
        border: .all(borderColor: .new(s.dark ? 0xff89c6ed : 0xff2c628b)),
        gradient: s.dark
            ? gloss(0xff243744, 0xff304555, 0xff364c5e, 0xff435e74)
            : gloss(0xffc4e5f6, 0xffb1d8ef, 0xff99c8e6, 0xff75b7df),
        boxShadow: s.relief(pressed: true),
      ),
      onDisabled: .new(
        border: .all(borderColor: .new(s.dark ? 0xff565656 : 0xffb8b8b8)),
        gradient: LinearGradient(
          angle: 180,
          colors: s.dark ? const [.new(0xff414141), .new(0xff383838)] : const [.new(0xfff3f3f3), .new(0xffe6e6e6)],
        ),
      ),
    );
  }
}
