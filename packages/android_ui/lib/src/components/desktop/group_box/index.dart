import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show GroupBox;

part 'm2.dart';
part 'm3.dart';

/// 标题、正文与分隔线均由基础分组绘制。
class const AndroidGroupBox({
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
        dividerColor: theme.dividerColor == null
            ? context.useM3
                  ? vars.dividerColor
                  : vars.currentColor.withValues(alpha: .12)
            : null,
      ).merge(themeData),
      child: child,
    );
  }
}
