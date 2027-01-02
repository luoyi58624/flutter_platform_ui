import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {IosVersion version = .ios26}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: WidgetsApp(
        color: const .new(0xffffffff),
        builder: (context, _) => Center(child: SizedBox(width: 260, child: child)),
      ),
    );
  }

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
    Widget picker({bool disabled = false}) => IosPicker<int>(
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
    tester.semantics.increase(find.semantics.byLabel('人数'));
    await tester.pumpAndSettle();
    expect(model.value, 3);
    await tester.pumpWidget(host(picker(disabled: true), version: .ios18));
    await tester.drag(wheels, const .new(0, -86), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(model.value, 3);
  });

  testWidgets('受控滚轮停稳后父级未接受时归位，外部回传不重复请求', (tester) async {
    final calls = <int>[];
    Widget picker(int value) => IosPicker<int>(
      value: value,
      items: [for (var i = 0; i < 5; i++) .new(value: i)],
      onChanged: calls.add,
    );
    await tester.pumpWidget(host(picker(1)));
    controller(tester, 0).jumpToItem(3);
    await tester.pumpAndSettle();
    expect(calls, [3]);
    expect(controller(tester, 0).selectedItem, 1);
    await tester.pumpWidget(host(picker(3)));
    await tester.pumpAndSettle();
    expect(controller(tester, 0).selectedItem, 3);
    expect(calls, [3]);
  });

  testWidgets('拖动中不提前提交，停到禁用项自动吸附，切换外观保留位置', (tester) async {
    final calls = <int>[];
    final model = ValueNotifier(1);
    addTearDown(model.dispose);
    final picker = IosPicker<int>(
      modelValue: model,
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
      host(IosDatePicker(modelValue: date, minimumDate: .new(2023), maximumDate: .new(2025, 3, 2))),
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
    await tester.pumpWidget(host(IosDatePicker(modelValue: date)));
    await tester.tap(row(0, '2025'));
    await tester.tap(row(1, '02'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2025, 2, 28));
    expect(controller(tester, 2).selectedItem, 27);
  });

  testWidgets('日期吸附中再次按下、立即反向拖动，不会被上次的居中任务截断', (tester) async {
    final date = ValueNotifier(DateTime(2026, 6, 12));
    addTearDown(date.dispose);
    final changes = <int>[];
    await tester.pumpWidget(host(IosDatePicker(modelValue: date, onChanged: (v) => changes.add(v.day))));
    final days = controller(tester, 2);
    final center = tester.getCenter(wheels.at(2));
    final first = await tester.startGesture(center);
    await first.moveBy(const .new(0, -20));
    await first.moveBy(const .new(0, -47));
    await tester.pump(const .new(milliseconds: 200));
    await first.up();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 16));
    final second = await tester.startGesture(center);
    final caught = days.offset;
    await tester.pump(const .new(milliseconds: 16));
    expect(changes, isEmpty, reason: '按停惯性不是一次新的选择');
    expect(days.offset, closeTo(caught, .01));
    await second.moveBy(const .new(0, 22));
    await tester.pump();
    await second.moveBy(const .new(0, 84));
    await tester.pump(const .new(milliseconds: 200));
    expect(days.offset, lessThan(caught - 60));
    await second.up();
    await tester.pumpAndSettle();
    expect(changes, [days.selectedItem + 1]);
    expect(date.value.day, lessThan(12));
  });

  testWidgets('桌面和网页可按住鼠标连续拖动月份，松开后立即再次拖动', (tester) async {
    final date = ValueNotifier(DateTime(2026, 2, 12));
    addTearDown(date.dispose);
    await tester.pumpWidget(host(IosDatePicker(modelValue: date)));
    for (var i = 0; i < 2; i++) {
      final previous = date.value.month;
      await tester.drag(wheels.at(1), const .new(0, -64), kind: .mouse);
      await tester.pumpAndSettle();
      expect(date.value.month, greaterThan(previous));
      expect(controller(tester, 1).selectedItem, date.value.month - 1);
    }
  });

  testWidgets('按停后原地松手也提交当前行，下一笔短拖可立即继续', (tester) async {
    final changes = <int>[];
    final date = ValueNotifier(DateTime(2026, 6, 12));
    addTearDown(date.dispose);
    await tester.pumpWidget(host(IosDatePicker(modelValue: date, onChanged: (v) => changes.add(v.day))));
    final center = tester.getCenter(wheels.at(2));
    final drag = await tester.startGesture(center);
    await drag.moveBy(const .new(0, -20));
    await drag.moveBy(const .new(0, -40));
    await tester.pump(const .new(milliseconds: 200));
    await drag.up();
    await tester.pump();
    final stop = await tester.startGesture(center);
    await tester.pump();
    expect(changes, isEmpty);
    final caught = controller(tester, 2).selectedItem + 1;
    await stop.up();
    await tester.pumpAndSettle();
    expect(changes, [caught]);
    final next = await tester.startGesture(center);
    await next.moveBy(const .new(0, -34));
    await tester.pump(const .new(milliseconds: 200));
    await next.up();
    await tester.pumpAndSettle();
    expect(changes, [caught, caught + 1]);
  });

  testWidgets('日期内嵌长页时拖动和鼠标滚轮只操作命中的列，外页不跟着滚', (tester) async {
    final parent = GlobalKey<ScrollState>();
    final date = ValueNotifier(DateTime(2026, 6, 12));
    addTearDown(date.dispose);
    await tester.pumpWidget(
      host(
        SizedBox(
          height: 240,
          child: Scroll(
            key: parent,
            primary: false,
            children: [
              IosDatePicker(modelValue: date),
              const SizedBox(height: 640),
            ],
          ),
        ),
      ),
    );
    await tester.drag(wheels.at(1), const .new(0, -60));
    await tester.pumpAndSettle();
    expect(parent.currentState!.offset, 0);
    expect(date.value.month, greaterThan(6));
    expect(date.value.day, 12);
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(wheels.at(2)), scrollDelta: const .new(0, 36)),
    );
    await tester.pumpAndSettle();
    expect(parent.currentState!.offset, 0);
    expect(date.value.day, 13);

    date.value = .new(2026, 12, 31);
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(wheels.at(2)), scrollDelta: const .new(0, 36)),
    );
    await tester.pumpAndSettle();
    expect(date.value.day, 31);
    expect(parent.currentState!.offset, greaterThan(0));
  });

  testWidgets('外部越界只修正显示，包含起止日期且不接受倒置范围', (tester) async {
    final date = ValueNotifier(DateTime(2020));
    addTearDown(date.dispose);
    final first = DateTime(2026, 4, 25);
    final last = DateTime(2026, 5, 3);
    expect(() => IosDatePicker(minimumDate: last, maximumDate: first), throwsArgumentError);
    await tester.pumpWidget(host(IosDatePicker(modelValue: date, minimumDate: first, maximumDate: last)));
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
