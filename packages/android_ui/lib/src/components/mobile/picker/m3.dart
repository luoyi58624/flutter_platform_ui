part of 'index.dart';

extension<T extends Object> on AndroidPickerState<T> {
  Style _m3Option(BuildContext context, PickerOptionState<T> option) {
    final vars = Div.of(context);
    final muted = vars.textColor.withValues(alpha: .38);
    return .new(
      color: option.selected ? vars.onSecondaryContainer : vars.textColor,
      iconColor: option.selected ? vars.onSecondaryContainer : vars.iconColor,
      bgColor: option.selected ? vars.secondaryContainer : null,
      margin: const .symmetric(horizontal: 2),
      borderRadius: .circular((widget.itemExtent ?? 48) / 2),
      outline: option.focused ? .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2) : null,
      onDisabled: .new(color: muted, iconColor: muted, opacity: 1, cursor: SystemMouseCursors.forbidden),
    );
  }
}
