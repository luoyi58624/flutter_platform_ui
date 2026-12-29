import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {CupertinoVersion version = .ios26}) => WidgetsApp(
    color: const .new(0xffffffff),
    builder: (context, _) => ComponentProvider(
      components: CupertinoComponents(version: version),
      child: Center(child: SizedBox(width: 260, child: child)),
    ),
  );

  final wheels = find.byType(ListWheelScrollView);
  FixedExtentScrollController controller(WidgetTester tester, int column) =>
      tester.widget<ListWheelScrollView>(wheels.at(column)).controller! as FixedExtentScrollController;
  Finder row(int column, String text) =>
      find.descendant(of: wheels.at(column), matching: find.byWidgetPredicate((w) => w is Div && w.child == text));

  testWidgets('滚轮轻点、键盘和读屏跳过禁用行，外部改值后重新居中', (tester) async {
    final model = ValueNotifier(1);
    addTearDown(model.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget picker({bool disabled = false}) => CupertinoPicker<int>(
      modelValue: model,
      focusNode: focus,
      semanticLabel: '人数',
      disabled: disabled,
      items: const [
        .new(value: 1, label: '一人'),
        .new(value: 2, label: '两人', disabled: true),
        .new(value: 3, label: '三人'),
        .new(value: 4, label: '四人'),
      ],
    );
    await tester.pumpWidget(host(picker()));
    focus.requestFocus();
    await tester.pumpAndSettle();
    final div = find.byWidgetPredicate((w) => w is Div && w.focusNode == focus);
    final semantics = tester.widget<Div>(div).semantics!.properties;
    expect(semantics.value, '一人');
    expect(semantics.increasedValue, '三人');
    await tester.tap(row(0, '两人'), warnIfMissed: false);
    expect(model.value, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(model.value, 3);
    expect(controller(tester, 0).selectedItem, 2);
    await tester.tap(row(0, '四人'));
    await tester.pumpAndSettle();
    expect(model.value, 4);
    model.value = 1;
    await tester.pumpAndSettle();
    expect(controller(tester, 0).selectedItem, 0);
    semantics.onIncrease!();
    await tester.pumpAndSettle();
    expect(model.value, 3);
    await tester.pumpWidget(host(picker(disabled: true), version: .ios18));
    await tester.drag(wheels, const .new(0, -86), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(model.value, 3);
  });

  testWidgets('拖动中不提前提交，停到禁用项自动吸附，切换外观保留位置', (tester) async {
    final calls = <int>[];
    final picker = CupertinoPicker<int>(
      value: 1,
      items: [for (var i = 0; i < 10; i++) .new(value: i, disabled: i == 2)],
      onChanged: calls.add,
    );
    await tester.pumpWidget(host(picker, version: .ios18));
    final drag = await tester.startGesture(tester.getCenter(wheels));
    await drag.moveBy(const .new(0, -20));
    await tester.pump();
    await drag.moveBy(const .new(0, -36));
    await tester.pump(const .new(milliseconds: 220));
    expect(calls, isEmpty);
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, [3]);
    expect(controller(tester, 0).selectedItem, 3);
    await tester.pumpWidget(host(picker));
    await tester.pumpAndSettle();
    expect(controller(tester, 0).selectedItem, 3);
    expect(calls, [3]);
  });

  testWidgets('月末按闰年钳制，切换年份后日列随有效范围更新', (tester) async {
    final date = ValueNotifier(DateTime(2024, 1, 31, 18));
    addTearDown(date.dispose);
    await tester.pumpWidget(
      host(CupertinoDatePicker(modelValue: date, minimumDate: .new(2023), maximumDate: .new(2025, 3, 2))),
    );
    expect(wheels, findsNWidgets(3));
    await tester.tap(row(1, '02'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2024, 2, 29));
    expect(controller(tester, 2).selectedItem, 28);
    await tester.tap(row(0, '2025'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2025, 2, 28));
    await tester.tap(row(1, '03'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2025, 3, 2));
    expect(controller(tester, 2).selectedItem, 1);
    expect(row(2, '03'), findsNothing);
  });

  testWidgets('同一帧内两列先后选中时，第二列不覆盖第一列的新值', (tester) async {
    final date = ValueNotifier(DateTime(2024, 1, 31));
    addTearDown(date.dispose);
    await tester.pumpWidget(host(CupertinoDatePicker(modelValue: date)));
    await tester.tap(row(0, '2025'));
    await tester.tap(row(1, '02'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2025, 2, 28));
    expect(controller(tester, 2).selectedItem, 27);
  });

  testWidgets('外部越界只修正显示，包含起止日期且不接受倒置范围', (tester) async {
    final date = ValueNotifier(DateTime(2020));
    addTearDown(date.dispose);
    final first = DateTime(2026, 4, 25);
    final last = DateTime(2026, 5, 3);
    expect(() => CupertinoDatePicker(minimumDate: last, maximumDate: first), throwsArgumentError);
    await tester.pumpWidget(host(CupertinoDatePicker(modelValue: date, minimumDate: first, maximumDate: last)));
    expect(date.value, DateTime(2020));
    expect(row(2, '25'), findsOneWidget);
    expect(row(2, '24'), findsNothing);
    date.value = last;
    await tester.pumpAndSettle();
    expect(controller(tester, 2).selectedItem, 2);
    await tester.tap(row(1, '04'));
    await tester.pumpAndSettle();
    expect(date.value, first);
  });
}
