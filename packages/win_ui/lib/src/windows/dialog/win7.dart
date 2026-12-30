part of 'index.dart';

extension on ControlSkin {
  _DialogFace get _win7Dialog => (
    outer: .new(
      color: ink,
      fontSize: 13,
      bgColor: paper,
      border: .all(borderColor: edge),
      borderRadius: .circular(5),
      boxShadow: _dialogShadow,
    ),
    inner: const .new(padding: .all(1)),
  );
}
