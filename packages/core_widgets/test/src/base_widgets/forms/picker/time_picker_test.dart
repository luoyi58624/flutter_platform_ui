import 'dart:math' show Random;

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  test('步长/边界按整秒解析，返回最近合法时刻且同距偏早，空范围无默认值', () {
    final picker = TimePicker(
      min: .new(hours: 9, minutes: 10, seconds: 7),
      max: .new(hours: 10, minutes: 30),
      minuteStep: 10,
      secondStep: 7,
    );
    final legal = [
      for (var h = 9; h <= 10; h++)
        for (var m = 0; m < 60; m += 10)
          for (var s = 0; s < 60; s += 7) Duration(hours: h, minutes: m, seconds: s),
    ].where((d) => d >= picker.min! && d <= picker.max!).toList();
    for (final requested in [
      Duration.zero,
      Duration(hours: 9, minutes: 15),
      Duration(hours: 9, minutes: 59, seconds: 59),
      Duration(hours: 10, minutes: 22),
      Duration(days: 2),
    ]) {
      final expected = legal.reduce((a, b) => (a - requested).abs() <= (b - requested).abs() ? a : b);
      final resolution = picker.resolveParts(requested)!;
      expect(resolution.duration, expected);
      for (final (i, n) in resolution.selected.indexed) {
        expect(resolution.columns[i], contains(n));
      }
      expect(() => resolution.selected.add(0), throwsUnsupportedError);
    }
    expect(picker.resolve(null), legal.first);
    expect(TimePicker(minuteStep: 10).resolve(.new(minutes: 5)), Duration.zero);
    expect(
      TimePicker(min: .new(hours: 9, minutes: 59, seconds: 59), minuteStep: 10).resolve(null),
      Duration(hours: 10),
    );
    expect(TimePicker(min: .new(hours: 9, seconds: 1), max: .new(hours: 9, seconds: 2)).resolve(null), isNull);
    expect(TimePicker(secondStep: 1, min: .new(microseconds: 1), max: .new(milliseconds: 999)).resolve(null), isNull);
  });

  test('步长在非断言模式也受限，最近刻度按微秒比较，中点选择较早值', () {
    expect(() => TimePicker(hourStep: 0), throwsRangeError);
    expect(() => TimePicker(minuteStep: -1), throwsRangeError);
    expect(() => TimePicker(secondStep: 61), throwsRangeError);
    expect(() => TimePicker(secondStep: 0), throwsRangeError);
    expect(TimePicker().format(.zero), '00:00');
    expect(TimePicker(secondStep: 60).format(.zero), '00:00:00');
    expect(TimePicker(secondStep: 60).resolveParts(null)!.columns.last, [0]);
    final picker = TimePicker();
    expect(picker.resolve(const .new(seconds: 30)), Duration.zero);
    expect(picker.resolve(const .new(seconds: 30, microseconds: 1)), const Duration(minutes: 1));
    final seconds = TimePicker(secondStep: 7);
    expect(seconds.resolve(const .new(milliseconds: 3500)), Duration.zero);
    expect(seconds.resolve(const .new(milliseconds: 3501)), const Duration(seconds: 7));
    expect(seconds.resolve(const .new(seconds: 58, microseconds: 1)), const Duration(minutes: 1));
  });

  testWidgets('时分秒草稿确认才提交，表单空值重置，约束变化取消会话，空候选不可激活', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final form = GlobalKey<FormState>();
    final data = <String, dynamic>{'time': null};
    final changes = <Duration?>[];
    Widget host({bool empty = false}) => App(
      child: ElTestApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: Form(
              key: form,
              model: data,
              child: FormItem(
                prop: 'time',
                child: TimePicker(
                  key: key,
                  min: .new(hours: 9, minutes: 10, seconds: 5),
                  max: empty ? .new(hours: 9, minutes: 10, seconds: 6) : .new(hours: 10, minutes: 30),
                  minuteStep: 10,
                  secondStep: empty ? null : 5,
                  onChanged: changes.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
    await tester.pumpWidget(host());
    for (final confirm in [false, true]) {
      final result = key.currentState!.open();
      await tester.pumpAndSettle();
      tester.state<PickerState<int>>(find.byType(Picker<int>)).choose(2, 10);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.tap(button(confirm ? 'OK' : 'Cancel'));
      await tester.pumpAndSettle();
      expect(await result, confirm ? Duration(hours: 9, minutes: 10, seconds: 10) : null);
    }
    expect(changes, [Duration(hours: 9, minutes: 10, seconds: 10)]);
    expect(data['time'], changes.single);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.value, isNull);
    final old = key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(empty: true));
    await tester.pumpAndSettle();
    expect(await old, isNull);
    expect(key.currentState!.hasCandidates, false);
    expect(await key.currentState!.open(), isNull);
    expect(changes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  test('跨小时/非整除步长及微秒边界：解析与枚举全部合法刻度一致', () {
    final random = Random(1357);
    const day = Duration.microsecondsPerDay;
    int randomMicros(int limit) => (random.nextDouble() * limit).floor();
    for (var i = 0; i < 120; i++) {
      final start = randomMicros(day);
      final end = start + randomMicros(day - start);
      final picker = TimePicker(
        min: .new(microseconds: start),
        max: .new(microseconds: end),
        hourStep: random.nextInt(24) + 1,
        minuteStep: random.nextInt(60) + 1,
        secondStep: i.isEven ? random.nextInt(60) + 1 : null,
      );
      final allowed = <Duration>[];
      for (var h = 0; h < 24; h += picker.hourStep) {
        for (var m = 0; m < 60; m += picker.minuteStep) {
          for (var s = 0; s < 60; s += picker.secondStep ?? 60) {
            final time = Duration(hours: h, minutes: m, seconds: s);
            if (time >= picker.min! && time <= picker.max!) allowed.add(time);
          }
        }
      }
      for (final micros in [-1, randomMicros(day), day]) {
        final requested = Duration(microseconds: micros);
        final actual = picker.resolveParts(requested);
        final expected = allowed.isEmpty
            ? null
            : allowed.reduce((a, b) => (a - requested).abs() <= (b - requested).abs() ? a : b);
        expect(picker.resolve(requested), expected);
        expect(actual?.duration, expected);
        if (expected == null) continue;
        final hours = allowed.where((t) => t.inHours == expected.inHours);
        final minutes = hours.where((t) => t.inMinutes == expected.inMinutes);
        expect(actual!.columns, [
          allowed.map((t) => t.inHours).toSet().toList(),
          hours.map((t) => t.inMinutes % 60).toSet().toList(),
          if (picker.secondStep != null) minutes.map((t) => t.inSeconds % 60).toList(),
        ]);
      }
    }
  });
}
