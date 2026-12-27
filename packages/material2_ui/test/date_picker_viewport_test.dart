import 'package:material2_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material_ui/material_ui.dart' as material show CalendarDatePicker, Theme;

import 'support/host.dart';

void main() {
  testWidgets('暗色/RTL/双倍文字窄屏月历可滚动，安全区与键盘避让，外部值使旧会话失效', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(280, 760);
    tester.view.padding = FakeViewPadding(top: 20, bottom: 16);
    tester.view.viewInsets = FakeViewPadding(bottom: 200);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    final key = GlobalKey<DatePickerState>();
    final model = ValueNotifier<DateTime?>(DateTime(2026, 2, 6));
    addTearDown(model.dispose);
    await tester.pumpWidget(
      M2TestHost.build(
        M2DatePicker(key: key, modelValue: model),
        brightness: .dark,
        direction: .rtl,
      ),
    );
    final trigger = find.byWidgetPredicate((w) => w is Div && w.focusNode == key.currentState!.triggerFocusNode);
    expect(tester.getSize(trigger).height, 68);
    final result = key.currentState!.open();
    await tester.pumpAndSettle();
    final calendar = tester.element(find.byType(material.CalendarDatePicker));
    expect(material.Theme.of(calendar).brightness, Brightness.dark);
    expect(Directionality.of(calendar), TextDirection.rtl);
    expect(find.text('2026-02'), findsOneWidget);
    expect(tester.getCenter(find.text('1').last).dx, greaterThan(tester.getCenter(find.text('2').last).dx));
    expect(
      tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == 100)).style!.alignment,
      AlignmentDirectional.centerStart,
    );
    final panel = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == M2Shadow.elevation(24));
    final rect = tester.getRect(panel);
    expect(rect.left, greaterThanOrEqualTo(10));
    expect(rect.right, lessThanOrEqualTo(270));
    expect(rect.top, greaterThanOrEqualTo(30));
    expect(rect.bottom, lessThanOrEqualTo(550));
    expect(find.byType(Scroll), findsWidgets);
    model.value = DateTime(2026, 3, 1);
    await tester.pumpAndSettle();
    expect(await result, isNull);
    expect(key.currentState!.value, DateTime(2026, 3, 1));
    expect(tester.takeException(), isNull);
  });
}
