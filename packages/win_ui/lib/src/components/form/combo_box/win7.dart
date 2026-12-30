part of 'index.dart';

extension on ControlSkin {
  Style get _win7Panel => .new(
    bgColor: paper,
    color: controlInk,
    border: .all(borderColor: contrast ? editEdge : .new(dark ? 0xff636363 : 0xffbfbfbf)),
    padding: const .all(1),
    fontSize: controlFontSize,
    lineHeight: 1.3,
    boxShadow: const [.new(color: .new(0x40000000), blurRadius: 7, offset: .new(2, 3))],
  );
}
