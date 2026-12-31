part of 'switch.dart';

const _thumbStyle = Style(width: 16, height: 16, borderRadius: .all(.circular(8)), bgColor: .new(0xffffffff));

extension _SwitchStyle on _SwitchState {
  Style _trackStyle(BuildContext context) => .new(
    width: 40,
    height: 22,
    padding: const .all(3),
    borderRadius: const .all(.circular(11)),
    direction: Directionality.maybeOf(context),
    alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    bgColor: .new(value ? 0xff2861dd : 0xff78869b),
    opacity: loading ? .6 : 1,
  );
}
