part of 'index.dart';

extension<D> on AndroidButtonGroupState<D> {
  _Segment _m2Segment(StyleContext vars, ButtonThemeData theme, int index) => (
    ink: isSelected(index) ? vars.primary : vars.currentColor,
    fill: isSelected(index) ? vars.primary.withValues(alpha: .08) : const .new(0x00000000),
    disabled: theme.disabledColor,
    border: _m2Edge(vars, theme, isDisabled(index), isSelected(index)),
  );

  Color _m2Edge(StyleContext vars, ButtonThemeData theme, bool disabled, bool active) => active
      ? vars.primary
      : disabled
      ? theme.disabledBgColor
      : theme.borderColor ?? vars.currentColor;
}
