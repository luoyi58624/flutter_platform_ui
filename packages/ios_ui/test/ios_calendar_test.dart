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

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tapAt(tester.getCenter(label(text).last));
    await tester.pumpAndSettle();
  }

  testWidgets('浏览月历不提交，闰日、不可选日期和外部重置', (tester) async {
    final date = ValueNotifier(DateTime(2024, 2, 28));
    addTearDown(date.dispose);
    await tester.pumpWidget(
      host(
        IosCalendar(
          modelValue: date,
          style: .new(vars: {Tokens.picker: IosPickerThemeData(weekStart: 1)}),
          minimumDate: .new(2024, 2, 1),
          maximumDate: .new(2024, 4, 5),
          selectableDayPredicate: (day) => day.day != 27,
        ),
      ),
    );
    expect(tester.getTopLeft(label('一')).dx, lessThan(tester.getTopLeft(label('日')).dx));
    await tap(tester, '27');
    expect(date.value, DateTime(2024, 2, 28));
    tester.semantics.tap(find.semantics.byLabel('2024-02-29'));
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2024, 2, 29));
    await tester.tapAt(tester.getCenter(find.byType(Button).last));
    await tester.pumpAndSettle();
    expect(label('2024年3月'), findsOneWidget);
    expect(date.value, DateTime(2024, 2, 29));
    await tap(tester, '31');
    expect(date.value, DateTime(2024, 3, 31));
    date.value = DateTime(2024, 4, 5);
    await tester.pumpAndSettle();
    expect(label('2024年4月'), findsOneWidget);
    await tap(tester, '6');
    expect(date.value, DateTime(2024, 4, 5));
  });

  testWidgets('年份网格跳转后只在选择日时提交，横滑不修改已有值', (tester) async {
    final date = ValueNotifier(DateTime(2024, 2, 29));
    addTearDown(date.dispose);
    await tester.pumpWidget(host(IosCalendar(modelValue: date)));
    await tap(tester, '2024年2月');
    final selectYear = tester.widget<Div>(label('2025').last).semantics!.properties.onTap!;
    await tap(tester, '2025');
    // 年份格退出后，重复的读屏激活不能被当成某一天的确认。
    selectYear();
    await tester.pumpAndSettle();
    expect(label('2025年2月'), findsOneWidget);
    expect(date.value, DateTime(2024, 2, 29));
    // 相邻月可被分页视口预构建，只检查当前真正可操作的日期。
    expect(label('29').hitTestable(), findsNothing);
    await tester.tap(label('28').hitTestable());
    await tester.pumpAndSettle();
    expect(date.value, DateTime(2025, 2, 28));
    await tester.dragFrom(const .new(512, 330), const .new(-224, 0));
    await tester.pumpAndSettle();
    expect(label('2025年3月'), findsOneWidget);
    expect(date.value, DateTime(2025, 2, 28));
  });

  testWidgets('选择字段在完成后才提交，取消、背景改值会使旧草稿失效', (tester) async {
    final model = ValueNotifier<int?>(1);
    addTearDown(model.dispose);
    final events = <int?>[];
    await tester.pumpWidget(
      host(
        IosPickerField<int>(
          items: const [
            .new(value: 1, label: 'One'),
            .new(value: 2, label: 'Two'),
            .new(value: 3, label: 'Three'),
          ],
          modelValue: model,
          onChanged: events.add,
        ),
      ),
    );
    await tap(tester, 'One');
    await select(tester, 0, 'Two');
    expect(model.value, 1);
    await tap(tester, '取消');
    expect(model.value, 1);
    await tap(tester, 'One');
    await select(tester, 0, 'Two');
    await tap(tester, '完成');
    expect(model.value, 2);
    expect(events, [2]);
    await tap(tester, 'Two');
    await select(tester, 0, 'One');
    model.value = 3;
    await tester.pumpAndSettle();
    expect(wheels, findsNothing);
    expect(model.value, 3);
  });

  testWidgets('日期字段打开月历并返回业务值，时间字段保留午后读数', (tester) async {
    final date = ValueNotifier<DateTime?>(DateTime(2026, 2, 14));
    final time = ValueNotifier<Duration?>(const .new(hours: 15));
    addTearDown(date.dispose);
    addTearDown(time.dispose);
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: .min,
          children: [
            DatePicker(
              style: .new(vars: {Tokens.picker: IosPickerThemeData(calendar: true)}),
              modelValue: date,
            ),
            TimePicker(
              modelValue: time,
              style: .new(vars: {Tokens.picker: IosPickerThemeData(use24hFormat: false)}),
              minuteStep: 15,
            ),
          ],
        ),
      ),
    );
    await tap(tester, '2026-02-14');
    await tap(tester, '17');
    await tap(tester, '完成');
    expect(date.value, DateTime(2026, 2, 17));
    await tap(tester, '3:00 下午');
    await select(tester, 1, '15');
    await tap(tester, '完成');
    expect(time.value, const Duration(hours: 15, minutes: 15));
  });

  testWidgets('候选全禁用时不打开会话', (tester) async {
    await tester.pumpWidget(
      host(const IosPickerField<int>(items: [.new(value: 4, disabled: true)], placeholder: 'None')),
    );
    await tap(tester, 'None');
    expect(wheels, findsNothing);
  });
}
