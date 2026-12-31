part of 'index.dart';

extension<D> on AndroidButtonGroupState<D> {
  _Segment _m2Segment(StyleContext vars, int index) => (
    ink: isSelected(index) ? vars.primary : vars.currentColor,
    fill: isSelected(index) ? vars.primary.withValues(alpha: .08) : const .new(0x00000000),
    disabled: themeData.disabledColor,
    border: _m2Edge(vars, isDisabled(index), isSelected(index)),
  );

  Color _m2Edge(StyleContext vars, bool disabled, bool active) => active
      ? vars.primary
      : disabled
      ? themeData.disabledBgColor
      : themeData.borderColor!;
}
