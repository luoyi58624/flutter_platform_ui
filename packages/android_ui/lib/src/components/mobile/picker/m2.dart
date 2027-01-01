part of 'index.dart';

extension<T extends Object> on AndroidPickerState<T> {
  Style _m2Option(BuildContext context, PickerOptionState<T> option) {
    final vars = Div.of(context);
    final ink = option.selected ? vars.primary : vars.currentColor;
    return .new(
      color: ink,
      iconColor: option.selected ? ink : ink.withValues(alpha: .60),
      bgColor: option.selected ? ink.withValues(alpha: option.focused ? .16 : .08) : null,

      onDisabled: .new(
        color: vars.currentColor.withValues(alpha: .38),
        iconColor: vars.currentColor.withValues(alpha: .38),
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
      ),
    );
  }
}
