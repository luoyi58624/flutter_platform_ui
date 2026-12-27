import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> open(WidgetTester tester, String name) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label(name)));
    await tester.tap(label(name));
    await tester.pumpAndSettle();
  }

  testWidgets('开关示例在保存完成后才切换', (tester) async {
    await open(tester, '开关');
    final controls = find.byType(Switch);
    expect(controls, findsNWidgets(3));
    final sync = tester.renderObject<RenderDiv>(controls.at(1));
    await tester.tap(controls.at(1));
    await tester.pump();
    expect(sync.semantics!.properties.toggled, isFalse);
    expect(label('…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(sync.semantics!.properties.toggled, isTrue);
    expect(label('…'), findsNothing);
  });

  testWidgets('标签示例在窄屏上可筛选、删除和恢复', (tester) async {
    await open(tester, '标签');
    await tester.tap(label('美食'));
    await tester.pump();
    final other = find.byWidgetPredicate((w) => w is Tag && w.label == '摄影');
    expect(tester.state<TagState>(other).disabled, isTrue);
    final close = find.descendant(
      of: find.byType(Tag),
      matching: find.byWidgetPredicate((w) => w is Div && w.child == '×'),
    );
    await tester.tap(close.first);
    await tester.pumpAndSettle();
    expect(label('杭州'), findsNothing);
    await tester.tap(label('恢复全部'));
    await tester.pumpAndSettle();
    expect(label('杭州'), findsOneWidget);
  });
}
