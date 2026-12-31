part of 'index.dart';

extension on ControlSkin {
  _Field get _win10Field => (
    options: classic ? ControlSkin.nativeEdges : const .new(pixelSnap: true),
    edge: classic
        ? editEdge
        : dark
        ? edge
        : const .new(0xff858585),
    disabled: classic ? editDisabled : edge,
    radius: .zero,
    inset: classic ? 3 : 5,
    outline: false,
    shadows: null,
  );
}
