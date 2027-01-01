import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final dial = find.byKey(const ValueKey('time-dial'));
  Finder unit(int index) => find.byKey(ValueKey('time-part-$index'));
  String? digits(WidgetTester tester, int index) => tester.widget<Div>(unit(index)).semantics!.properties.value;
  bool selected(WidgetTester tester, int index) => tester.widget<Div>(unit(index)).selected == true;
  void narrow(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  for (final direction in TextDirection.values) {
    testWidgets('$direction 输入法切至内层表盘，方向和 Enter 只改草稿，确认及退出各自作用于当前层', (tester) async {
      narrow(tester);
      final key = GlobalKey<TimePickerState>(), origin = GlobalKey(), input = GlobalKey<InputState>();
      final changes = <Duration?>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox.expand(key: origin),
          direction: direction,
          brightness: direction == TextDirection.rtl ? .dark : .light,
        ),
      );
      bool? parent;
      AndroidDialogConfirm.show(
        origin.currentContext!,
        title: '调度',
        confirmText: '保存',
        cancelText: '放弃',
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Input(key: input, themeData: AndroidInputThemeData(error: true), placeholder: '活动名称'),
              const SizedBox(height: 16),
              AndroidTimePicker(
                key: key,
                value: const Duration(hours: 9, minutes: 30),
                showSeconds: true,
                minuteStep: 5,
                secondStep: 5,
                onChanged: changes.add,
              ),
            ],
          ),
        ),
      ).then((value) => parent = value);
      await tester.pumpAndSettle();
      final field = key.currentState!;
      await tester.tap(find.byType(Input));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'hangzhou',
          selection: TextSelection.collapsed(offset: 8),
          composing: TextRange(start: 0, end: 8),
        ),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(input.currentState!.isComposing, isTrue);
      await press(tester, LogicalKeyboardKey.tab);
      expect(field.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(input.currentState!.isComposing, isFalse);
      await press(tester, LogicalKeyboardKey.enter);
      expect(tester.widget<Div>(dial).focusNode!.hasPrimaryFocus, isTrue);
      expect(dial.hitTestable(at: const Alignment(0, .96)), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(digits(tester, 0), '10');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selected(tester, 1), isTrue);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(digits(tester, 1), '35');
      await press(tester, LogicalKeyboardKey.numpadEnter);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.enter);
      expect(selected(tester, 2), isTrue);
      expect(digits(tester, 2), '55');
      expect(changes, isEmpty);
      expect(parent, isNull);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);
      expect(changes, [const Duration(hours: 10, minutes: 35, seconds: 55)]);
      expect(field.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(input.currentState!.text, 'hangzhou');
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.escape);
      expect(field.isOpen, isFalse);
      expect(field.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(changes, hasLength(1));
      expect(field.value, changes.single);
      expect(parent, isNull);
      await press(tester, LogicalKeyboardKey.escape);
      expect(parent, isFalse);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('圆内有效拖动独占，系统取消和多指撤回，中心留空仍能滚动外层', (tester) async {
    narrow(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 420);
    final key = GlobalKey<TimePickerState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTimePicker(key: key, value: const Duration(hours: 9, minutes: 30), showSeconds: true, minuteStep: 5),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.tap(find.byType(AndroidTimePicker));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(dial).focusNode!.hasPrimaryFocus, isFalse);
    final box = tester.getRect(dial);
    // 420 高的 IME 仍放得下双圈：6 点可直接触达，不能只能拖到上半圈。
    expect(box.width, greaterThanOrEqualTo(184));
    expect(box.bottom, lessThanOrEqualTo(760 - 420 - 48));
    expect(dial.hitTestable(at: const Alignment(0, .95)), findsOneWidget);
    final radius = box.width * .41;
    Future<TestGesture> toNoon() async {
      final touch = await tester.startGesture(box.center - Offset(radius, 0));
      await touch.moveBy(Offset(0, -box.width * .15));
      await tester.pump(const Duration(milliseconds: 20));
      await touch.moveTo(box.center - Offset(0, radius));
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.getRect(dial), box);
      expect(digits(tester, 0), '12');
      return touch;
    }

    final cancelled = await toNoon();
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(digits(tester, 0), '09');
    expect(selected(tester, 0), isTrue);
    final interrupted = await toNoon();
    final second = await tester.startGesture(box.center + Offset(radius, 0));
    await second.moveBy(const Offset(0, 36));
    await interrupted.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(digits(tester, 0), '09');
    expect(selected(tester, 0), isTrue);
    final committed = await toNoon();
    await committed.up();
    await tester.pumpAndSettle();
    expect(selected(tester, 1), isTrue);
    expect(digits(tester, 0), '12');
    // 再缩短到无法放下完整表盘时，留白起手仍须能滚动。
    tester.view.viewInsets = const FakeViewPadding(bottom: 470);
    await tester.pumpAndSettle();
    final shortBox = tester.getRect(dial);
    // 已聚焦的表盘随键盘上移，中心向下拖应能找回完整标题，向上拖可返回 6 点。
    await tester.dragFrom(shortBox.center, const Offset(0, 84));
    await tester.pumpAndSettle();
    final top = tester.getRect(dial);
    expect(top.top, greaterThan(shortBox.top));
    await tester.dragFrom(top.center, const Offset(0, -84));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(dial).dy, lessThan(top.top));
    expect(digits(tester, 1), '30');
    expect(selected(tester, 1), isTrue);
    await press(tester, LogicalKeyboardKey.escape);
    expect(key.currentState!.value, const Duration(hours: 9, minutes: 30));
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('从禁用内圈划入外圈不激活；切换标题后可直接用键盘调节分钟', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTimePicker(
          value: const Duration(hours: 9, minutes: 30),
          min: const Duration(hours: 9),
          max: const Duration(hours: 9, minutes: 50),
          minuteStep: 5,
        ),
      ),
    );
    await tester.tap(find.byType(AndroidTimePicker));
    await tester.pumpAndSettle();
    final box = tester.getRect(dial);
    await tester.dragFrom(box.center - Offset(box.width * .25, 0), Offset(-box.width * .16, 0));
    await tester.pumpAndSettle();
    expect(selected(tester, 0), isTrue);
    await tester.tap(unit(1));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(digits(tester, 1), '35');
    await press(tester, LogicalKeyboardKey.end);
    expect(digits(tester, 1), '50');
    await press(tester, LogicalKeyboardKey.enter);
    expect(selected(tester, 1), isTrue);
    await press(tester, LogicalKeyboardKey.escape);
  });
}
