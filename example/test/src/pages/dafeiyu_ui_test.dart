import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/dafeiyu_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((widget) => widget is Div && widget.child == text);

  testWidgets('大肥鱼 UI 入口可以打开，按钮、开关和对话框都有回应', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();

    final entry = label('大肥鱼 UI');
    await ScrollScope.reveal(tester.element(entry));
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(DafeiyuUiPage), findsOneWidget);

    await ScrollScope.reveal(tester.element(label('点我一下')));
    await tester.tap(label('点我一下'));
    await tester.pump();
    expect(label('主按钮已经陪你点了 1 次'), findsOneWidget);

    await ScrollScope.reveal(tester.element(label('柔和动效')));
    await tester.tap(label('柔和动效'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isFalse);

    await ScrollScope.reveal(tester.element(label('打开对话框')));
    await tester.tap(label('打开对话框'));
    await tester.pumpAndSettle();
    expect(label('嗨，主人～'), findsOneWidget);
    await tester.tap(label('收到啦'));
    await tester.pumpAndSettle();
    expect(label('嗨，主人～'), findsNothing);
  });
}
