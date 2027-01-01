import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/calendar.dart';
import 'support/host.dart';

void main() {
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
  Finder frame(DatePickerState state) =>
      find.byWidgetPredicate((w) => w is Div && w.focusNode == state.triggerFocusNode);

  testWidgets('日期和时间卡面接受整数与相对最小高度，不对合法样式做 double 强转', (tester) async {
    final date = GlobalKey<DatePickerState>();
    final time = GlobalKey<TimePickerState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        Column(
          mainAxisSize: .min,
          children: [
            DatePicker(key: date, style: .new(minHeight: 64)),
            SizedBox(
              height: 200,
              child: Center(
                child: TimePicker(
                  key: time,
                  style: .new(minHeight: '50%'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    expect(tester.getSize(frame(date.currentState!)).height, 64);
    final timeFrame = find.byWidgetPredicate((w) => w is Div && w.focusNode == time.currentState!.triggerFocusNode);
    expect(tester.getSize(timeFrame).height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });

  testWidgets('离线月历：切换月份和星期标题使用宿主提供的中文回退字体', (tester) async {
    final key = GlobalKey<DatePickerState>();
    const fonts = ['Host SC', 'Host JP'];
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        style: const .new(fontFamily: 'Host', fontFamilyFallback: fonts),
        child: WidgetsApp(
          color: const .new(0xffffffff),
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN')],
          localizationsDelegates: AndroidComponents.localizationsDelegates,
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          builder: (context, child) => child!,
          home: Center(
            child: DatePicker(key: key, value: DateTime(2026, 2, 6)),
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    for (final label in ['2026年2月', '一', '日']) {
      final style = Div.of(tester.element(CalendarProbe.text(label).first)).textStyle;
      expect(style.fontFamily, 'Host', reason: label);
      expect(style.fontFamilyFallback, fonts, reason: label);
    }
  });

  testWidgets('200/44 输入卡面与 M2 月历边界、100 高标题/340 网格，草稿取消确认各自独立', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        DatePicker(
          key: key,
          value: DateTime(2026, 2, 6),
          min: DateTime(2026, 2, 3),
          max: DateTime(2026, 2, 9),
          onChanged: changes.add,
        ),
      ),
    );
    expect(tester.getSize(frame(key.currentState!)), Size(200, 44));
    expect(tester.widget<Div>(frame(key.currentState!)).style!.borderRadius, BorderRadius.circular(4));
    for (final confirm in [false, true]) {
      await tester.tap(frame(key.currentState!));
      await tester.pumpAndSettle();
      expect(tester.getSize(CalendarProbe.panel).height, 340);
      expect(find.descendant(of: CalendarProbe.panel, matching: find.byType(PageView)), findsOneWidget);
      for (var n = 1; n <= 28; n++) {
        final props = tester.widget<Div>(CalendarProbe.cell('$n')).semantics!.properties;
        expect(props.enabled, n >= 3 && n <= 9, reason: '日期 $n');
        expect(props.onTap != null, props.enabled);
        expect(props.selected, n == 6);
        if (n == 1 || n == 6 || n == 7) {
          // 可用、选中和禁用日期都应读出完整年月日，而不只是一个孤立数字。
          expect(
            find.semantics.byPredicate((node) => node.label == props.label && node.flagsCollection.isButton),
            findsOne,
          );
        }
      }
      final header = find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == 100);
      expect(
        find.descendant(of: header, matching: find.byWidgetPredicate((w) => w is Div && w.child == '2026-02-06')),
        findsOneWidget,
      );
      expect(tester.getSize(header).height, 100);
      expect(tester.widget<Div>(header).style!.fontSize, 28);
      await tester.tap(CalendarProbe.text('7').last);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(find.byWidgetPredicate((w) => w is Div && w.child == '2026-02-07'), findsOneWidget);
      await tester.tap(button(confirm ? 'OK' : 'CANCEL'));
      await tester.pumpAndSettle();
    }
    expect(changes, [DateTime(2026, 2, 7)]);
    expect(key.currentState!.triggerFocusNode.hasPrimaryFocus, true);
  });

  testWidgets('键盘打开/返回与遮罩不提交，禁用和只读门禁，填充/错误样式及唯一表单错误', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final form = GlobalKey<FormState>();
    final data = <String, dynamic>{'date': null};
    Widget scene({bool readOnly = false, bool disabled = false}) => AndroidTestHost.build(
      Form(
        key: form,
        model: data,
        rules: {
          'date': [RequiredFormRule(message: '请选择日期')],
        },
        child: FormItem(
          prop: 'date',
          child: DatePicker(
            key: key,
            placeholder: '选择日期',
            readOnly: readOnly,
            disabled: disabled,
            style: .new(vars: {Tokens.input: AndroidInputThemeData(filled: true)}),
          ),
        ),
      ),
    );
    await tester.pumpWidget(scene());
    form.currentState!.validate();
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '请选择日期'), findsOneWidget);
    final state = key.currentState!;
    final style = tester.widget<Div>(frame(state)).style!;
    expect(style.border!.borderTop.borderWidth, 0);
    expect(style.border!.borderBottom.borderColor, Div.of(tester.element(frame(state))).error);
    state.triggerFocusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(state.isOpen, true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(state.value, isNull);
    final second = state.open();
    await tester.pumpAndSettle();
    await tester.tapAt(Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await second, isNull);
    await tester.pumpWidget(scene(readOnly: true));
    expect(await state.open(), isNull);
    await tester.pumpWidget(scene(disabled: true));
    expect(await state.open(), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('闰年跨月翻页后边界外日期不可点，切换回月末再确认只提交一次', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        DatePicker(
          key: key,
          value: DateTime(2024, 2, 28),
          min: DateTime(2024, 2, 28, 8),
          max: DateTime(2024, 3, 1, 20),
          onChanged: changes.add,
        ),
      ),
    );
    await tester.tap(frame(key.currentState!));
    await tester.pumpAndSettle();
    Finder date(String iso) => find.descendant(
      of: find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == 100),
      matching: find.byWidgetPredicate((w) => w is Div && w.child == iso),
    );
    await tester.tap(CalendarProbe.text('27').last);
    await tester.pumpAndSettle();
    expect(date('2024-02-28'), findsOneWidget);
    await tester.tap(CalendarProbe.control('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(CalendarProbe.text('2').last);
    await tester.pumpAndSettle();
    expect(date('2024-02-28'), findsOneWidget);
    await tester.tap(CalendarProbe.text('1').last);
    await tester.pumpAndSettle();
    expect(date('2024-03-01'), findsOneWidget);
    await tester.tap(CalendarProbe.control('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(CalendarProbe.text('29').last);
    await tester.pumpAndSettle();
    expect(date('2024-02-29'), findsOneWidget);
    expect(changes, isEmpty);
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2024, 2, 29)]);
  });

  testWidgets('RTL 键盘进入月历，向左跨闰日到次月；Esc 不提交草稿', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        DatePicker(
          key: key,
          value: DateTime(2024, 2, 29),
          min: DateTime(2024, 2, 28),
          max: DateTime(2024, 3, 1),
          onChanged: changes.add,
        ),
        direction: .rtl,
      ),
    );
    final state = key.currentState!;
    state.triggerFocusNode.requestFocus();
    await tester.pump();
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.enter);
    final leap = tester.widget<Div>(CalendarProbe.cell('29')).semantics!.properties;
    expect(find.semantics.byPredicate((node) => node.label == leap.label && node.flagsCollection.isButton), findsOne);
    final selected = Focus.of(tester.element(CalendarProbe.text('29').last));
    for (var i = 0; i < 6 && !selected.hasFocus; i++) {
      await press(LogicalKeyboardKey.tab);
    }
    expect(selected.hasFocus, isTrue);
    await press(LogicalKeyboardKey.arrowLeft);
    await press(LogicalKeyboardKey.enter);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '2024-03-01'), findsOneWidget);
    await press(LogicalKeyboardKey.escape);
    expect(changes, isEmpty);
    expect(state.value, DateTime(2024, 2, 29));
    expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
  });
}
