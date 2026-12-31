part of 'index.dart';

extension<D> on AndroidButtonGroupState<D> {
  /// 选中段使用次级容器色，分隔线与整组外框相同，不随选中位置跳色。
  _Segment _m3Segment(StyleContext vars, ButtonThemeData theme, int index) => (
    ink: isSelected(index) ? vars.onSecondaryContainer : vars.currentColor,
    fill: !isSelected(index)
        ? const .new(0x00000000)
        : isDisabled(index)
        ? vars.textColor.withValues(alpha: .12)
        : vars.secondaryContainer,
    disabled: vars.textColor.withValues(alpha: .38),
    border: _m3Edge(vars, theme, isDisabled(index)),
  );

  Color _m3Edge(StyleContext vars, ButtonThemeData theme, bool disabled) =>
      disabled ? vars.textColor.withValues(alpha: .12) : theme.borderColor ?? vars.outline;
}
