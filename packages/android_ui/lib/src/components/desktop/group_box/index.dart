import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show GroupBox;

part 'm2.dart';
part 'm3.dart';

/// 分组标题跟随主色，底线跟随所在区域前景。标题、正文与分隔线均由基础分组绘制。
class const AndroidGroupBox({
  super.key,
  final Object? title,
  final Style? style,
  final Style? contentStyle,
  final GroupBoxThemeData? themeData,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _buildM2(context);
}
