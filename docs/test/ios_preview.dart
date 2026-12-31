import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart' show App, Components, CupertinoComponents;

/// 在文档最窄的可用区域中运行完整应用，保留 Navigator 和弹层。
extension IosPreview on WidgetTester {
  Future<void> preview(
    Widget app, {
    double width = 232,
    double height = 516,
    CupertinoComponents components = const .new(version: .ios26),
  }) async {
    Components.instance = components;
    await pumpWidget(
      App(
        child: Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(width: width, height: height, child: app),
          ),
        ),
      ),
    );
    await pumpAndSettle();
  }

  /// 同时匹配基础组件和品牌组件的可见文案。
  Finder label(String text) =>
      find.byWidgetPredicate((widget) => widget is Div && widget.child == text);

  /// 点击文案所在位置，让外层按钮或设置行处理点击。
  Future<void> tapLabel(String text) async {
    await tapAt(getCenter(label(text).last));
    await pumpAndSettle();
  }
}
