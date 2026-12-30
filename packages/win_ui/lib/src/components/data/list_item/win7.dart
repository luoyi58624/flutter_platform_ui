part of 'index.dart';

extension on ControlSkin {
  _RowColors get _win7Row => (
    fill: .new(dark ? 0xff20496a : 0xffe1f0ff),
    edge: .new(dark ? 0xff60cdff : 0xff84acdd),
    pressed: dark ? null : const .new(angle: 180, colors: [.new(0xffc5def4), .new(0xffdbedff)]),
    selected: dark ? null : const .new(angle: 180, colors: [.new(0xfff2f9ff), .new(0xffcce5fb)]),
  );
}
