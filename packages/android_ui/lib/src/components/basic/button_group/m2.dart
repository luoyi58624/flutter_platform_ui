part of 'index.dart';

extension<T> on AndroidButtonGroup<T> {
  _Segment _m2Segment(StyleContext vars, ButtonGroupItemState<T> state) => (
    ink: state.selected ? vars.primary : vars.currentColor,
    fill: state.selected ? vars.primary.withValues(alpha: .08) : const .new(0x00000000),
    disabled: state.buttonTheme!.disabledColor,
    border: _m2Edge(vars, state.buttonTheme!, state.disabled, state.selected),
  );

  Color _m2Edge(StyleContext vars, Style theme, bool disabled, bool active) => active
      ? vars.primary
      : disabled
      ? theme.disabledBgColor
      : theme.border?.borderTop.borderColor ?? vars.currentColor;
}
