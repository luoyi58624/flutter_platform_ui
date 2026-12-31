part of 'index.dart';

extension on ControlSkin {
  _Field get _win7Field => (
    options: const .new(pixelSnap: true),
    edge: edge,
    disabled: edge,
    radius: .circular(2),
    inset: 5,
    outline: true,
    shadows: relief(pressed: true),
  );
}
