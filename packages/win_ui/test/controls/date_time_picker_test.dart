import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  Finder day(String label) => find.byKey(ValueKey(label));
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
  Future<void> click(WidgetTester t, Finder target) async {
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  testWidgets('日期草稿含端点，取消不提交；跨年键盘导航从当前月而非旧选中日继续', (t) async {
    final value = ValueNotifier<DateTime?>(DateTime(2024, 1, 31));
    addTearDown(value.dispose);
    var commits = 0;
    await t.pumpWidget(
      WinStage.build(
        DatePicker(
          modelValue: value,
          onChanged: (_) => commits++,
          style: .new(vars: {Tokens.picker: WinPickerThemeData(today: DateTime(2024, 1, 24))}),
          min: DateTime(2023, 12, 15),
          max: DateTime(2024, 3, 1),
        ),
        fluent: true,
      ),
    );
    await t.pumpAndSettle();
    final field = find.byType(DatePicker);
    expect(t.getSize(field).height, 32);
    await click(t, field);
    await press(t, .pageUp);
    expect(day('2023年12月31日'), findsOne);
    expect(t.widget<WinCommandButton>(day('2023年12月14日')).onPressed, isNull);
    await press(t, .home);
    expect(t.widget<WinCommandButton>(day('2023年12月15日')).selected, isTrue);
    await press(t, .escape);
    expect(commits, 0);
    expect(value.value, DateTime(2024, 1, 31));
    await click(t, field);
    await press(t, .pageDown);
    expect(day('2024年2月29日'), findsOne);
    await press(t, .arrowRight);
    expect(t.widget<WinCommandButton>(day('2024年3月1日')).selected, isTrue);
    await press(t, .arrowRight);
    expect(t.widget<WinCommandButton>(day('2024年3月2日')).onPressed, isNull);
    expect(commits, 0);
    await click(t, button('确定'));
    expect(value.value, DateTime(2024, 3, 1));
    expect(commits, 1);
  });

  testWidgets('逐层选择年、月不写回，外部模型更新令旧日期会话失效', (t) async {
    final value = ValueNotifier<DateTime?>(null);
    addTearDown(value.dispose);
    await t.pumpWidget(
      WinStage.build(
        DatePicker(
          modelValue: value,
          style: .new(vars: {Tokens.picker: WinPickerThemeData(today: DateTime(2026, 12, 23))}),
        ),
        dark: true,
      ),
    );
    await t.pumpAndSettle();
    await click(t, find.byType(DatePicker));
    await click(t, day('calendar-period'));
    await click(t, day('calendar-period'));
    final pickYear = t.widget<WinCommandButton>(day('2024')).onPressed!;
    await click(t, day('2024'));
    pickYear();
    await t.pumpAndSettle();
    await click(t, day('2 月'));
    expect(day('2024年2月29日'), findsOne);
    expect(value.value, isNull);
    await click(t, day('2024年2月29日'));
    expect(value.value, isNull);
    value.value = DateTime(2020, 8, 26);
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsNothing);
    expect(find.winText('2020/08/26'), findsOne);
  });

  testWidgets('时间草稿的第一列可以直接键盘操作，跨列和时分秒范围只在确认后提交', (t) async {
    final value = ValueNotifier<Duration?>(const Duration(hours: 9, minutes: 45));
    addTearDown(value.dispose);
    await t.pumpWidget(
      WinStage.build(
        TimePicker(
          modelValue: value,
          min: const Duration(hours: 9, minutes: 30),
          max: const Duration(hours: 11, minutes: 12, seconds: 30),
          minuteStep: 15,
          secondStep: 30,
          showSeconds: true,
        ),
        fluent: true,
      ),
    );
    await t.pumpAndSettle();
    final field = find.byType(TimePicker);
    await click(t, field);
    await press(t, .arrowDown);
    await press(t, .arrowRight);
    await press(t, .home);
    await press(t, .arrowRight);
    await press(t, .arrowDown);
    expect(value.value, const Duration(hours: 9, minutes: 45));
    await click(t, button('确定'));
    expect(value.value, const Duration(hours: 10, seconds: 30));
    await click(t, field);
    await press(t, .end);
    await click(t, button('取消'));
    expect(value.value, const Duration(hours: 10, seconds: 30));
  });

  testWidgets('空时间范围及只读日期不可打开；变更步长会取消旧面板', (t) async {
    var step = 1;
    late StateSetter update;
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) {
            update = set;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TimePicker(min: const Duration(minutes: 12), max: const Duration(minutes: 14), minuteStep: step),
                DatePicker(readOnly: true),
              ],
            );
          },
        ),
        scale: 2,
        components: const .new(win7: true),
      ),
    );
    await t.pumpAndSettle();
    await click(t, find.byType(TimePicker));
    expect(find.byType(WinDialog), findsOne);
    update(() => step = 5);
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsNothing);
    await click(t, find.byType(TimePicker));
    await click(t, find.byType(DatePicker));
    expect(find.byType(WinDialog), findsNothing);
  });
}
