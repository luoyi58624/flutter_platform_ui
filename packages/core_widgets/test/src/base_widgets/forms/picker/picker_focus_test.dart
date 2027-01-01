import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusVisibility;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  for (final date in [true, false]) {
    testWidgets('${date ? '日期' : '时间'}触摸激活接住焦点，不重唤旧输入法；程序打开保留原焦点', (tester) async {
      final input = GlobalKey<InputState>();
      final dt = GlobalKey<DatePickerState>();
      final tm = GlobalKey<TimePickerState>();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final ring = FocusVisibility(focus);
      addTearDown(ring.dispose);
      final next = FocusNode();
      addTearDown(next.dispose);
      var handoff = false, flashed = false;
      ring.addListener(() => flashed |= ring.value);
      void changed(Object? _) {
        if (handoff) next.requestFocus();
      }

      Widget app({bool disabled = false, bool readOnly = false}) => App(
        child: ElTestApp(
          home: Center(
            child: SizedBox(
              width: 280,
              child: Column(
                mainAxisSize: .min,
                children: [
                  SizedBox(
                    height: 44,
                    child: Input(key: input, focusNode: next),
                  ),
                  if (date)
                    DatePicker(
                      key: dt,
                      onChanged: changed,
                      focusNode: focus,
                      value: DateTime(2026, 1, 1),
                      disabled: disabled,
                      readOnly: readOnly,
                    )
                  else
                    TimePicker(
                      key: tm,
                      onChanged: changed,
                      focusNode: focus,
                      value: const Duration(hours: 9, minutes: 30),
                      disabled: disabled,
                      readOnly: readOnly,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      final trigger = find.byWidgetPredicate((w) => w is Div && w.focusNode == focus);
      Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
      await tester.pumpWidget(app());
      await tester.tap(find.byType(Input));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'hangzhou',
          selection: TextSelection.collapsed(offset: 8),
          composing: TextRange(start: 0, end: 8),
        ),
      );
      await tester.pump();
      expect(input.currentState!.isComposing, isTrue);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.tap(button('OK'));
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(flashed, isFalse);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(input.currentState!.text, 'hangzhou');
      expect(input.currentState!.isComposing, isFalse);

      await tester.tap(find.byType(Input));
      await tester.pumpAndSettle();
      final result = date ? dt.currentState!.open() : tm.currentState!.open();
      await tester.pumpAndSettle();
      await tester.tap(button('Cancel'));
      await tester.pumpAndSettle();
      expect(await result, isNull);
      expect(focus.hasPrimaryFocus, isFalse);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      final stale = tester.widget<Div>(trigger).semantics!.properties.onTap!;
      // 读屏激活与触摸共用门禁；确认回调主动移交的焦点不能被面板退出覆盖。
      handoff = true;
      stale();
      await tester.pumpAndSettle();
      tester.state<PickerState<int>>(find.byType(Picker<int>)).choose(date ? 2 : 0, date ? 2 : 10);
      await tester.pumpAndSettle();
      await tester.tap(button('OK'));
      await tester.pumpAndSettle();
      expect(next.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      for (final disabled in [true, false]) {
        await tester.pumpWidget(app(disabled: disabled, readOnly: !disabled));
        await tester.pumpAndSettle();
        stale();
        await tester.pumpAndSettle();
        expect(button('OK'), findsNothing);
        expect(focus.hasPrimaryFocus, isFalse);
        expect(tester.testTextInput.hasAnyClients, isTrue);
      }
    }, variant: TargetPlatformVariant.only(.android));
  }
}
