part of 'index.dart';

extension<T> on AndroidButtonGroup<T> {
  /// 选中段使用次级容器色，分隔线与整组外框相同，不随选中位置跳色。
  _Segment _m3Segment(StyleContext vars, ButtonGroupItemState<T> state) => (
    ink: state.selected ? vars.onSecondaryContainer : vars.currentColor,
    fill: !state.selected
        ? const .new(0x00000000)
        : state.disabled
        ? vars.textColor.withValues(alpha: .12)
        : vars.secondaryContainer,
    disabled: vars.textColor.withValues(alpha: .38),
    border: _m3Edge(vars, state.buttonTheme!, state.disabled),
  );

  Color _m3Edge(StyleContext vars, Style theme, bool disabled) =>
      disabled ? vars.textColor.withValues(alpha: .12) : theme.border?.borderTop.borderColor ?? vars.outline;
}
