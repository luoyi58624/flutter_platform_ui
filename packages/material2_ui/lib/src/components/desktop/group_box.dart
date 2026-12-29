import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show GroupBox;

/// 分组标题跟随主色，底线跟随所在区域前景。标题、正文与分隔线均由基础分组绘制。
class const M2GroupBox({
  super.key,
  final Object? title,
  final Style? style,
  final Style? contentStyle,
  final GroupBoxThemeData? themeData,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
