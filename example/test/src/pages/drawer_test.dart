import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('窄屏抽屉选择城市后更新页面，取消保留上次结果', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    Future<void> tap(String text) async {
      await ScrollScope.reveal(tester.element(label(text)));
      await tester.tap(label(text));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tap('抽屉');
    await tap('从右侧打开');
    await tap('上海');
    expect(label('当前城市 · 上海'), findsOneWidget);
    await tap('双向连续');
    expect(label('选择城市'), findsOneWidget);
    await tap('取消');
    expect(label('选择城市'), findsNothing);
    expect(label('当前城市 · 上海'), findsOneWidget);
  });
}
