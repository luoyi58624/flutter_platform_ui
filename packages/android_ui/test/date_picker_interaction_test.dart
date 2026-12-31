import 'package:flutter/services.dart';
import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/calendar.dart';
import 'support/host.dart';

void main() {
  final calendar = CalendarProbe.panel;
  Finder day(int n) => CalendarProbe.text('$n').last;
  Finder caption(String date) => find.byWidgetPredicate((w) => w is Div && w.child == date);
  void rotate(WidgetTester tester, {bool landscape = true}) {
    tester.view.physicalSize = landscape ? const Size(760, 320) : const Size(320, 760);
    tester.view.viewInsets = FakeViewPadding(bottom: landscape ? 154 : 320);
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<DatePickerState> open(
    WidgetTester tester,
    List<DateTime?> changes, {
    TextDirection direction = TextDirection.rtl,
    bool limited = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.65;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    rotate(tester, landscape: false);
    final key = GlobalKey<DatePickerState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDatePicker(
          key: key,
          value: DateTime(2024, 2, 29),
          min: limited ? DateTime(2024, 2, 28, 15) : DateTime(2024),
          max: limited ? DateTime(2024, 3, 1, 9) : DateTime(2024, 4, 30),
          onChanged: changes.add,
        ),
        direction: direction,
        brightness: direction == .rtl ? .dark : .light,
      ),
    );
    key.currentState!.triggerFocusNode.requestFocus();
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.enter);
    for (var i = 0; i < 6 && !Focus.of(tester.element(day(29))).hasFocus; i++) {
      await press(tester, LogicalKeyboardKey.tab);
    }
    expect(Focus.of(tester.element(day(29))).hasFocus, isTrue);
    return key.currentState!;
  }

  /// 验收日期整格的命中范围，而不只看月份标题或焦点节点是否存在。
  void visible(WidgetTester tester, int n) {
    final focus = Focus.of(tester.element(day(n)));
    expect(focus.hasPrimaryFocus, isTrue);
    final active = CalendarProbe.cell('$n');
    expect(tester.widget<Div>(active).semantics!.properties.focused, isTrue);
    final cell = tester.getRect(active);
    final viewport = tester.getRect(find.ancestor(of: calendar, matching: find.byType(Scroll)).first);
    expect(cell.top, greaterThanOrEqualTo(viewport.top - .01));
    expect(cell.bottom, lessThanOrEqualTo(viewport.bottom + .01));
    expect(day(n).hitTestable(), findsOneWidget);
  }

  for (final direction in TextDirection.values) {
    testWidgets('$direction 横屏 IME：跨月和翻页只焦点定位到可选日期，滚动可见，确认单次提交', (tester) async {
      final changes = <DateTime?>[];
      final field = await open(tester, changes, direction: direction);
      final next = direction == .ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
      final previous = direction == .ltr ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;
      rotate(tester);
      await tester.pumpAndSettle();
      visible(tester, 29);
      await press(tester, next);
      visible(tester, 1);
      await press(tester, next);
      visible(tester, 1);
      await tester.tap(day(2));
      await tester.pumpAndSettle();
      expect(caption('2024-02-29').hitTestable(), findsOneWidget);
      await press(tester, previous);
      visible(tester, 29);
      await press(tester, previous);
      visible(tester, 28);
      await press(tester, previous);
      visible(tester, 28);
      await press(tester, LogicalKeyboardKey.pageDown);
      visible(tester, 1);
      await press(tester, LogicalKeyboardKey.pageDown);
      visible(tester, 1);
      await press(tester, LogicalKeyboardKey.pageUp);
      visible(tester, 28);
      await press(tester, LogicalKeyboardKey.pageUp);
      visible(tester, 28);
      await press(tester, LogicalKeyboardKey.pageDown);
      await press(tester, LogicalKeyboardKey.enter);
      expect(caption('2024-03-01').hitTestable(), findsOneWidget);
      expect(field.isOpen, isTrue);
      expect(changes, isEmpty);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);
      expect(changes, [DateTime(2024, 3, 1)]);
      expect(field.triggerFocusNode.hasPrimaryFocus, isTrue);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('触摸转横屏后月份按钮仍可见，滚动时草稿固定，点选日期和确认分开', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.65;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    rotate(tester, landscape: false);
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDatePicker(
          value: DateTime(2024, 2, 29),
          min: DateTime(2024, 2, 28),
          max: DateTime(2024, 3, 1),
          onChanged: changes.add,
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.tap(find.byType(AndroidDatePicker));
    await tester.pumpAndSettle();
    rotate(tester);
    await tester.pumpAndSettle();
    await tester.tap(CalendarProbe.control('Next month'));
    await tester.pumpAndSettle();
    final draft = caption('2024-02-29').hitTestable();
    final center = tester.getCenter(draft);
    final top = tester.getTopLeft(calendar).dy;
    final start = Offset(tester.getCenter(calendar).dx, top + 70);
    await tester.dragFrom(start, const Offset(0, -79), touchSlopY: 4);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(calendar).dy, lessThan(top));
    expect(tester.getCenter(draft), center);
    await tester.tap(day(2));
    await tester.pumpAndSettle();
    expect(draft, findsOneWidget);
    await tester.tap(day(1));
    await tester.pumpAndSettle();
    expect(caption('2024-03-01').hitTestable(), findsOneWidget);
    expect(changes, isEmpty);
    await tester.tap(find.byWidgetPredicate((w) => w is Button && w.child == 'OK'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2024, 3, 1)]);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('先翻月再转屏，保留浏览月份、星期移动和日期焦点；取消不提交', (tester) async {
    final changes = <DateTime?>[];
    final field = await open(tester, changes, limited: false);
    final original = tester.element(calendar);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(CalendarProbe.text('2024-03'), findsOneWidget);
    rotate(tester);
    await tester.pumpAndSettle();
    expect(tester.element(calendar), same(original));
    expect(CalendarProbe.text('2024-03'), findsOneWidget);
    visible(tester, 29);
    await press(tester, LogicalKeyboardKey.arrowUp);
    visible(tester, 22);
    await press(tester, LogicalKeyboardKey.pageDown);
    visible(tester, 22);
    rotate(tester, landscape: false);
    await tester.pumpAndSettle();
    expect(tester.element(calendar), same(original));
    expect(CalendarProbe.text('2024-04'), findsOneWidget);
    visible(tester, 22);
    await press(tester, LogicalKeyboardKey.enter);
    expect(caption('2024-04-22'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(changes, isEmpty);
    expect(field.value, DateTime(2024, 2, 29));
    expect(field.triggerFocusNode.hasPrimaryFocus, isTrue);
  }, variant: TargetPlatformVariant.only(.android));

  for (final direction in TextDirection.values) {
    testWidgets('$direction：左右滑动翻月不提交、跨年选月保留日期且不越界', (tester) async {
      final key = GlobalKey<DatePickerState>();
      final changes = <DateTime?>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          AndroidDatePicker(
            key: key,
            value: .new(2024, 1, 31),
            min: .new(2024),
            max: .new(2025, 2, 20),
            onChanged: changes.add,
          ),
          direction: direction,
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      final page = find.descendant(of: calendar, matching: find.byType(PageView));
      final dx = direction == .ltr ? -255.0 : 255.0;
      await tester.drag(page, .new(dx, 0));
      await tester.pumpAndSettle();
      expect(CalendarProbe.text('2024-02'), findsOneWidget);
      expect(caption('2024-01-31'), findsWidgets);
      expect(changes, isEmpty);
      await tester.tap(CalendarProbe.text('2024-02'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: calendar, matching: find.byType(VirtualGrid)), findsOneWidget);
      await tester.tap(CalendarProbe.text('2025'));
      await tester.pumpAndSettle();
      expect(CalendarProbe.text('2025-02'), findsOneWidget);
      expect(tester.widget<Div>(CalendarProbe.cell('21')).semantics!.properties.enabled, isFalse);
      await tester.tap(day(20));
      await tester.pumpAndSettle();
      expect(caption('2025-02-20'), findsOneWidget);
      expect(changes, isEmpty);
      await tester.tap(find.byWidgetPredicate((w) => w is Button && w.child == 'OK'));
      await tester.pumpAndSettle();
      expect(changes, [DateTime(2025, 2, 20)]);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('键盘跨过年份网格视口后可激活年份，Home / End 限制在目标月，Esc 不提交', (tester) async {
    final key = GlobalKey<DatePickerState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDatePicker(key: key, value: .new(2024, 2, 29), min: .new(1995), max: .new(2050, 2, 26)),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    final header = find.ancestor(
      of: CalendarProbe.text('2024-02'),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
    );
    expect(tester.getSemantics(header).getSemanticsData().flagsCollection.isExpanded.toBoolOrNull(), isFalse);
    await tester.tap(CalendarProbe.text('2024-02'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(header).getSemanticsData().flagsCollection.isExpanded.toBoolOrNull(), isTrue);
    expect(tester.widget<Div>(header).selected, isFalse);
    final focus = Focus.of(tester.element(CalendarProbe.text('2024')));
    focus.requestFocus();
    await tester.pumpAndSettle();
    await press(tester, .end);
    expect(CalendarProbe.text('2050').hitTestable(), findsOneWidget);
    await press(tester, .enter);
    expect(CalendarProbe.text('2050-02'), findsOneWidget);
    await press(tester, .home);
    visible(tester, 1);
    await press(tester, .end);
    visible(tester, 26);
    await press(tester, .space);
    expect(caption('2050-02-26'), findsOneWidget);
    await press(tester, .escape);
    expect(key.currentState!.value, DateTime(2024, 2, 29));
  });
}
