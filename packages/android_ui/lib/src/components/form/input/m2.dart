part of 'index.dart';

extension on StyleContext {
  _FieldColors _m2Field(Color ink, bool filled) => (
    fill: filled ? ink.withValues(alpha: .06) : const .new(0x00000000),
    edge: ink.withValues(alpha: filled ? .60 : .38),
    hint: ink.withValues(alpha: .54),
  );
}
