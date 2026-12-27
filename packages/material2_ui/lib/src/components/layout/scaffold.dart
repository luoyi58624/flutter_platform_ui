import 'package:core_widgets/base_widgets.dart' show Scaffold;

import '../../core.dart';
import '../../theme.dart';

/// 应用页面。底栏高度、键盘避让和消息的定位由基础页面统一处理。
class const M2Scaffold({
  super.key,
  final Widget? appBar,
  final Widget? body,
  final Widget? footer,
  final Style? style,
  final bool resizeToAvoidBottomInset = true,
  final bool extendBody = false,
  final bool extendBodyBehindAppBar = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(
    context,
    (context) => Scaffold(
      style: Style(bgColor: Div.of(context).bgColor).merge(style),
      appBar: appBar,
      body: body,
      footer: footer,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      extendBody: extendBody,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
    ),
  );
}
