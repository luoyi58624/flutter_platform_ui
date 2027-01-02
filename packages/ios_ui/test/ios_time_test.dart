import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child) {
    Components.instance = const IosComponents(version: .ios26);
    return App(
      child: IosApp(
        home: Center(child: SizedBox(width: 300, child: child)),
      ),
    );
  }

  final wheels = find.byType(ListWheelScrollView);
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder row(int i, String text) => find.descendant(of: wheels.at(i), matching: label(text));
  Future<void> select(WidgetTester tester, int column, String text) async {
    await tester.tapAt(tester.getCenter(row(column, text).first));
    await tester.pumpAndSettle();
  }

  test('没有合法刻度、倒置范围或步长不能整除时拒绝配置', () {
    expect(() => IosTimerPicker(minuteInterval: 7), throwsArgumentError);
    expect(() => IosTimePicker(secondInterval: 0), throwsArgumentError);
    expect(() => IosTimePicker(secondInterval: 7), throwsArgumentError);
    expect(
      () => IosTimePicker(minimumTime: const .new(minutes: 2), maximumTime: const .new(minutes: 4), minuteInterval: 5),
      throwsArgumentError,
    );
    expect(
      () => IosDatePicker(
        mode: .time,
        minimumDate: .new(2024, 1, 1, 0, 0, 1),
        maximumDate: .new(2024, 1, 1, 0, 4),
        minuteInterval: 5,
      ),
      throwsArgumentError,
    );
  });

  testWidgets('跨年联动日期与时间，首尾按刻度向内收敛', (tester) async {
    final date = ValueNotifier(DateTime(2024, 12, 31, 23, 55));
    addTearDown(date.dispose);
    await tester.pumpWidget(
      host(
        IosDatePicker(
          mode: .dateAndTime,
          modelValue: date,
          minuteInterval: 5,
          minimumDate: .new(2024, 12, 31, 23, 52, 1),
          maximumDate: .new(2025, 1, 1, 0, 7),
        ),
      ),
    );
    expect(wheels, findsNWidgets(3));
    expect(row(2, '50'), findsNothing);
    await select(tester, 0, '01-01');
    expect(date.value, DateTime(2025, 1, 1, 0, 5));
    await select(tester, 2, '00');
    expect(date.value, DateTime(2025));
    await select(tester, 0, '12-31');
    expect(date.value, DateTime(2024, 12, 31, 23, 55));
  });

  testWidgets('12 小时制区分正午和午夜，保持日期并同步模型', (tester) async {
    final date = ValueNotifier(DateTime(2024, 2, 29, 12, 30));
    addTearDown(date.dispose);
    await tester.pumpWidget(
      host(
        IosDatePicker(
          mode: .time,
          modelValue: date,
          minuteInterval: 15,
          style: const .new(vars: {Tokens.picker: IosPickerThemeData(use24hFormat: false)}),
        ),
      ),
    );
    expect(row(0, '12'), findsOneWidget);
    await select(tester, 2, '上午');
    expect(date.value, DateTime(2024, 2, 29, 0, 30));
    await select(tester, 0, '1');
    await select(tester, 1, '45');
    await select(tester, 2, '下午');
    expect(date.value, DateTime(2024, 2, 29, 13, 45));
  });

  testWidgets('年月模式进入前一个月，结果不早于起始日', (tester) async {
    final date = ValueNotifier(DateTime(2026, 2, 28));
    addTearDown(date.dispose);
    await tester.pumpWidget(host(IosDatePicker(mode: .monthYear, modelValue: date, minimumDate: .new(2026, 1, 26))));
    expect(wheels, findsNWidgets(2));
    await select(tester, 1, '01');
    expect(date.value, DateTime(2026, 1, 26));
    await select(tester, 1, '02');
    expect(date.value, DateTime(2026, 2, 1));
  });

  testWidgets('当天时间步长和上下界在小时切换后仍然生效', (tester) async {
    final time = ValueNotifier(const Duration(hours: 8, minutes: 50));
    addTearDown(time.dispose);
    await tester.pumpWidget(
      host(
        IosTimePicker(
          modelValue: time,
          minuteInterval: 10,
          minimumTime: const .new(hours: 8, minutes: 43),
          maximumTime: const .new(hours: 9, minutes: 25),
        ),
      ),
    );
    expect(row(1, '40'), findsNothing);
    await select(tester, 0, '09');
    expect(time.value, const Duration(hours: 9, minutes: 20));
    await select(tester, 1, '10');
    expect(time.value, const Duration(hours: 9, minutes: 10));
    await select(tester, 0, '08');
    expect(time.value, const Duration(hours: 8, minutes: 50));

    await tester.pumpWidget(host(IosTimePicker(modelValue: time, secondInterval: 15)));
    await select(tester, 2, '30');
    expect(time.value, const Duration(hours: 8, minutes: 50, seconds: 30));
  });

  testWidgets('计时器的三种列组合、异步重设与秒步长', (tester) async {
    final value = ValueNotifier(const Duration(minutes: 25));
    addTearDown(value.dispose);
    Widget pane(IosTimerPickerMode mode) =>
        host(IosTimerPicker(mode: mode, modelValue: value, minuteInterval: 5, secondInterval: 15));
    await tester.pumpWidget(pane(.ms));
    expect(wheels, findsNWidgets(2));
    await select(tester, 1, '15');
    expect(value.value, const Duration(minutes: 25, seconds: 15));
    await tester.pumpWidget(pane(.hms));
    await tester.pumpAndSettle();
    expect(wheels, findsNWidgets(3));
    await select(tester, 0, '01');
    expect(value.value, const Duration(hours: 1, minutes: 25, seconds: 15));
    value.value = const .new(hours: 1, minutes: 55);
    await tester.pumpWidget(pane(.hm));
    await tester.pumpAndSettle();
    expect(wheels, findsNWidgets(2));
    await select(tester, 1, '50');
    expect(value.value, const Duration(hours: 1, minutes: 50));
  });

  testWidgets('多列滚轮的左右键按阅读方向换列，不能写入只读路径', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    final value = ValueNotifier([1, 10]);
    addTearDown(value.dispose);
    Widget view({bool rtl = false, bool readOnly = false}) => host(
      Directionality(
        textDirection: rtl ? .rtl : .ltr,
        child: Picker<int>(
          key: key,
          modelValue: value,
          readOnly: readOnly,
          columns: const [
            [.new(value: 1), .new(value: 2)],
            [.new(value: 10), .new(value: 11)],
          ],
        ),
      ),
    );
    await tester.pumpWidget(view());
    key.currentState!.focusColumn(0);
    await tester.pump();
    await tester.sendKeyEvent(.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(value.value, [1, 11]);
    await tester.pumpWidget(view(rtl: true));
    await tester.sendKeyEvent(.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(value.value, [2, 11]);
    await tester.pumpWidget(view(readOnly: true));
    await tester.pump();
    final first = tester.widget<Div>(
      find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.slider == true).first,
    );
    expect(first.focusNode!.hasFocus, isTrue);
    expect(first.semantics!.properties.readOnly, isTrue);
    expect(first.semantics!.properties.onDecrease, isNull);
    await tester.sendKeyEvent(.arrowUp);
    await tester.pumpAndSettle();
    expect(value.value, [2, 11]);
  });

  testWidgets('级联切换后旧读屏操作不能提交新分支的同序号选项', (tester) async {
    final value = ValueNotifier([1, 10]);
    addTearDown(value.dispose);
    await tester.pumpWidget(
      host(
        Picker<int>(
          modelValue: value,
          options: const [
            .new(value: 1, children: [.new(value: 10), .new(value: 11)]),
            .new(value: 2, children: [.new(value: 20), .new(value: 21)]),
          ],
        ),
      ),
    );
    VoidCallback increase() => tester
        .widget<Div>(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.onIncrease != null).last)
        .semantics!
        .properties
        .onIncrease!;
    final old = increase();
    await select(tester, 0, '2');
    expect(value.value, [2, 20]);
    old();
    await tester.pumpAndSettle();
    expect(value.value, [2, 20]);
    increase()();
    await tester.pumpAndSettle();
    expect(value.value, [2, 21]);
  });

  testWidgets('联动切换会丢弃旧子路径，独立列保留其他列选择', (tester) async {
    final model = ValueNotifier(['JP', 'Kyoto']);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Picker<String>(
          modelValue: model,
          options: const [
            .new(
              value: 'JP',
              children: [
                .new(value: 'Kyoto'),
                .new(value: 'Tokyo'),
              ],
            ),
            .new(
              value: 'NO',
              children: [
                .new(value: 'Bergen', disabled: true),
                .new(value: 'Oslo'),
              ],
            ),
          ],
        ),
      ),
    );
    await select(tester, 0, 'NO');
    expect(model.value, ['NO', 'Oslo']);
    expect(row(1, 'Kyoto'), findsNothing);
    await tester.pumpWidget(
      host(
        Picker<String>(
          modelValue: model,
          style: const .new(
            vars: {Tokens.picker: IosPickerThemeData(selectionOverlay: SizedBox.shrink(key: ValueKey('custom-band')))},
          ),
          columns: const [
            [.new(value: 'AM'), .new(value: 'PM')],
            [.new(value: 'Oslo'), .new(value: 'Kyoto')],
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('custom-band')), findsOneWidget);
    await select(tester, 0, 'PM');
    expect(model.value, ['PM', 'Oslo']);
  });
}
