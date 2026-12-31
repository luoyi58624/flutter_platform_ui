import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show SelectionStyle;

import '../../div/support/el_test_app.dart' as host;
import 'components.dart';

export '../../div/support/el_test_app.dart' show ElTestScaffold;

class ElTestApp extends host.ElTestApp {
  const ElTestApp({
    super.key,
    super.home,
    super.builder,
    super.navigatorKey,
    super.scrollBehavior,
    this.selectionStyle,
  });

  /// 在测试入口一次性安装选区反馈，文档和浮层使用同一份预设。
  final SelectionStyle? selectionStyle;

  @override
  Widget build(BuildContext context) {
    Components.instance = TestSelectionComponents(selectionStyle);
    return App(child: super.build(context));
  }
}
