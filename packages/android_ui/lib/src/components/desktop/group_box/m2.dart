part of 'index.dart';

extension on AndroidGroupBox {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<GroupBoxThemeData>(Tokens.groupBox)!;
    return GroupBox(
      title: title,
      style: style,
      contentStyle: contentStyle,
      themeData: GroupBoxThemeData(
        titleStyle: theme.titleStyle?.color == null ? .new(color: vars.primary) : null,
        dividerColor: theme.dividerColor == null ? vars.currentColor.withValues(alpha: .12) : null,
      ).merge(themeData),
      child: child,
    );
  }
}
