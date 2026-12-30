import 'dart:math' show pi;

import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder button(String label) => find.byWidgetPredicate((w) => w is AndroidButton && w.child == label);

  testWidgets('200/44 输入卡面与 96 高标题，秒步长/边界和读屏调节只改草稿，确认提交一次', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final changes = <Duration?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTimePicker(
          key: key,
          min: Duration(hours: 9, minutes: 10, seconds: 5),
          max: Duration(hours: 10, minutes: 30),
          minuteStep: 10,
          secondStep: 5,
          showSeconds: true,
          onChanged: changes.add,
        ),
      ),
    );
    final trigger = find.byWidgetPredicate((w) => w is Div && w.focusNode == key.currentState!.triggerFocusNode);
    expect(tester.getSize(trigger), Size(200, 44));
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == 96)).height, 96);
    await tester.tap(find.byKey(ValueKey('time-part-2')));
    await tester.pumpAndSettle();
    final slider = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '选择秒');
    final semantics = tester.ensureSemantics();
    expect(tester.widget<Div>(slider).semantics!.properties.value, '05');
    expect(tester.widget<Div>(slider).semantics!.properties.onDecrease, isNull);
    // 不直接调用声明上的回调：节点必须真的进入读屏树，且可通过平台调节。
    final dial = find.semantics.byLabel('选择秒');
    expect(dial, findsOne);
    tester.semantics.increase(dial);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(slider).semantics!.properties.value, '10');
    expect(changes, isEmpty);
    semantics.dispose();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(changes, [Duration(hours: 9, minutes: 10, seconds: 10)]);
    expect(key.currentState!.triggerFocusNode.hasPrimaryFocus, true);
  });

  testWidgets('双圈点击和拖动自动进入下一单位，键盘调节/Home/End与取消不提交', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final changes = <Duration?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTimePicker(
          key: key,
          value: Duration(hours: 9),
          showSeconds: true,
          minuteStep: 5,
          onChanged: changes.add,
        ),
      ),
    );
    final result = key.currentState!.open();
    await tester.pumpAndSettle();
    final dial = find.byKey(ValueKey('time-dial'));
    final rect = tester.getRect(dial);
    final radius = rect.width / 2;
    await tester.tapAt(rect.center + Offset(radius * .50, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-0'))).semantics!.properties.value, '15');
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-1'))).selected, true);
    final gesture = await tester.startGesture(rect.center + Offset(0, -radius * .82));
    await gesture.moveTo(rect.center + Offset(radius * .82, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-1'))).semantics!.properties.value, '15');
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-2'))).selected, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-2'))).semantics!.properties.value, '59');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(ValueKey('time-part-2'))).semantics!.properties.value, '00');
    await tester.tap(button('CANCEL'));
    await tester.pumpAndSettle();
    expect(await result, isNull);
    expect(changes, isEmpty);
    expect(key.currentState!.value, Duration(hours: 9));
  });

  testWidgets('同帧连续按键逐步移动而不吞键，顶到边界后 Esc 取消并还原焦点', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final changes = <Duration?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTimePicker(
          key: key,
          value: const Duration(hours: 9, minutes: 5),
          min: const Duration(hours: 9),
          max: const Duration(hours: 9, minutes: 15),
          minuteStep: 5,
          onChanged: changes.add,
        ),
        brightness: .dark,
        direction: .rtl,
      ),
    );
    final state = key.currentState!;
    state.triggerFocusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(state.isOpen, isTrue);
    final dial = find.byKey(const ValueKey('time-dial'));
    final box = tester.getRect(dial);
    // 内圈 21 点被禁用，不应误选同方向的 9 点并跳到分钟。
    await tester.tapAt(box.center - Offset(box.width * .25, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(const ValueKey('time-part-0'))).selected, true);
    await tester.tapAt(box.center - Offset(box.width * .41, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(dial).focusNode!.hasPrimaryFocus, isTrue);
    // 此时 30 分越界，触摸它不吸附到 15 分。
    await tester.tapAt(box.center + Offset(0, box.width * .41));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(const ValueKey('time-part-1'))).semantics!.properties.value, '05');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(const ValueKey('time-part-1'))).semantics!.properties.value, '15');
    expect(tester.widget<Div>(find.byKey(const ValueKey('time-increase'))).disabled, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(state.isOpen, isFalse);
    expect(changes, isEmpty);
    expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
  });

  testWidgets('非整除步长在 56 与 00 间按真实角距取最近值，空白中心不跳单位', (tester) async {
    final key = GlobalKey<TimePickerState>();
    await tester.pumpWidget(
      AndroidTestHost.build(AndroidTimePicker(key: key, minuteStep: 7, value: const Duration(hours: 12))),
    );
    final result = key.currentState!.open();
    await tester.pumpAndSettle();
    final dial = tester.getRect(find.byKey(const ValueKey('time-dial')));
    await tester.tapAt(dial.center);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(find.byKey(const ValueKey('time-part-0'))).selected, true);
    final minutes = find.byKey(const ValueKey('time-part-1'));
    await tester.tap(minutes);
    await tester.pumpAndSettle();
    for (final (position, expected) in [(57, '56'), (59, '00'), (7, '07')]) {
      await tester.tapAt(dial.center + Offset.fromDirection(position * pi / 30 - pi / 2, dial.width * .41));
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(minutes).semantics!.properties.value, expected);
    }
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(await result, const Duration(hours: 12, minutes: 7));
  });
}
