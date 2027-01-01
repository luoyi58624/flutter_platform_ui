import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show GroupBoxState;

/// 标题、正文和分隔线使用公共布局，仅补充当前环境下的默认颜色。
class AndroidGroupBoxState extends GroupBoxState {
  @override
  GroupBoxThemeData get themeData {
    final vars = Div.of(context);
    return GroupBoxThemeData(
      titleStyle: .new(color: vars.primary),
      dividerColor: context.useM3 ? vars.dividerColor : vars.currentColor.withValues(alpha: .12),
    ).merge(super.themeData);
  }
}
