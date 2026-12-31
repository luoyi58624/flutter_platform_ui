part of 'index.dart';

extension on ControlSkin {
  _DialogFace get _win10Dialog => (
    outer: .new(
      color: ink,
      fontSize: fluent ? 14 : 13,
      bgColor: classic ? null : paper,
      border: classic ? null : .all(borderColor: fluent ? accent : edge, borderWidth: fluent ? 2 : 1),
      borderRadius: .zero,
      boxShadow: _dialogShadow,
    ),
    inner: .new(
      options: lines,
      bgColor: classic ? paper : null,
      border: classic ? .all(borderColor: edge) : null,
      padding: .all(fluent ? 2 : 1),
    ),
  );
}
