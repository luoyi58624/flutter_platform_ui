import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('$direction 日期与带秒时间：大字 200 宽保留末尾，充裕不缩小，极窄保留最小字号与原值语义', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.65;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final date = GlobalKey<DatePickerState>();
      final time = GlobalKey<TimePickerState>();
      for (final width in [200.0, 400.0, 112.0]) {
        await tester.pumpWidget(
          AndroidTestHost.build(
            SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: .stretch,
                mainAxisSize: .min,
                children: [
                  AndroidDatePicker(key: date, value: DateTime(2024, 2, 29)),
                  AndroidTimePicker(
                    key: time,
                    value: const Duration(hours: 17, minutes: 35, seconds: 55),
                    showSeconds: true,
                  ),
                  AndroidDatePicker(placeholder: '当前排期还没有选择'),
                ],
              ),
            ),
            direction: direction,
            brightness: direction == .rtl ? .dark : .light,
          ),
        );
        await tester.pumpAndSettle();
        for (final (text, node) in [
          ('2024-02-29', date.currentState!.triggerFocusNode),
          ('17:35:55', time.currentState!.triggerFocusNode),
        ]) {
          final trigger = find.byWidgetPredicate((w) => w is Div && w.focusNode == node);
          expect(tester.widget<Div>(trigger).semantics!.properties.value, text);
          expect(tester.getSize(trigger).width, width);
          final label = tester.renderObject<RenderBox>(find.byWidgetPredicate((w) => w is Div && w.child == text));
          final scale = label.getTransformTo(null).entry(0, 0);
          expect(scale * 16 * 1.65, greaterThanOrEqualTo(13.99));
          if (width >= 200) {
            expect(label.size.width + .1, greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity)));
          }
          if (width == 400) expect(scale, 1);
          final bounds = tester.getRect(trigger);
          final left = label.localToGlobal(Offset.zero).dx - bounds.left;
          final right = bounds.right - label.localToGlobal(label.size.topRight(Offset.zero)).dx;
          expect(left, greaterThanOrEqualTo(0));
          expect(right, greaterThanOrEqualTo(0));
          expect(direction == .rtl ? right : left, closeTo(12, .1));
        }
        final hint = find.byWidgetPredicate((w) => w is Div && w.child == '当前排期还没有选择');
        expect(tester.renderObject<RenderBox>(hint).getTransformTo(null).entry(0, 0), 1);
      }
    });
  }
}
