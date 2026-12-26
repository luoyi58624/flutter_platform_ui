import 'package:core_widgets/base_widgets.dart' show InputNumber, InputNumberState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  testWidgets('输入框示例自适应换行，人数和预算修改后刷新合计', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    addTearDown(tester.view.reset);
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    await tester.pumpWidget(MainApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(label('输入框'));
    await tester.tap(label('输入框'));
    await tester.pumpAndSettle();
    expect(find.byType(Input), findsNWidgets(3));
    expect(find.byType(InputNumber), findsNWidgets(2));
    expect(label('¥194.00'), findsOneWidget);
    expect(tester.getTopLeft(label('人均预算')).dy, greaterThan(tester.getTopLeft(label('参加人数')).dy));
    final people = find.byType(InputNumber).first;
    expect(find.descendant(of: people, matching: find.byType(Button)), findsNothing);
    await tester.tap(people);
    await tester.pump();
    await tester.tap(label('+').first);
    await tester.pumpAndSettle();
    expect(tester.state<InputNumberState>(people).focused, isTrue);
    expect(label('¥242.50'), findsOneWidget);
    final budget = tester.state<InputNumberState>(find.byType(InputNumber).last);
    budget.clear();
    await tester.pump();
    expect(label('—'), findsOneWidget);
    budget.insertText('12.5');
    tester.view.physicalSize = Size(800, 640);
    await tester.pumpAndSettle();
    expect(label('¥62.50'), findsOneWidget);
    expect(tester.getTopLeft(label('人均预算')).dy, tester.getTopLeft(label('参加人数')).dy);
    await tester.tap(find.byKey(ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.android}));
}
