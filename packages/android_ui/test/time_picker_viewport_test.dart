import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('暗色/RTL/双倍字号/窄屏键盘避让，禁用/只读/空范围与退场旧回调', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(260, 740);
    tester.view.padding = FakeViewPadding(top: 20, bottom: 16);
    tester.view.viewInsets = FakeViewPadding(bottom: 180);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey<TimePickerState>();
    Widget scene({bool disabled = false, bool readOnly = false, bool empty = false}) => AndroidTestHost.build(
      TimePicker(
        key: key,
        value: Duration(hours: 9, minutes: 30),
        min: empty ? Duration(hours: 9, seconds: 1) : null,
        max: empty ? Duration(hours: 9, seconds: 2) : null,
        disabled: disabled,
        readOnly: readOnly,
        style: .new(vars: {Tokens.input: AndroidInputThemeData(error: true, filled: true)}),
      ),
      brightness: .dark,
      direction: .rtl,
    );
    await tester.pumpWidget(scene());
    final trigger = find.byWidgetPredicate((w) => w is Div && w.focusNode == key.currentState!.triggerFocusNode);
    expect(tester.getSize(trigger).height, 68);
    final vars = Div.of(tester.element(trigger));
    expect(tester.widget<Div>(trigger).style!.border!.borderBottom.borderColor, vars.error);
    final pending = key.currentState!.open();
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('time-part-2')), findsNothing);
    final header = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == 96));
    expect(header.style!.bgColor, Div.of(tester.element(find.byKey(ValueKey('time-part-0')))).cardColor);
    final panel = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.elevation(24));
    final rect = tester.getRect(panel);
    expect(rect.left, greaterThanOrEqualTo(10));
    expect(rect.right, lessThanOrEqualTo(250));
    expect(rect.top, greaterThanOrEqualTo(30));
    expect(rect.bottom, lessThanOrEqualTo(550));
    final oldPart = tester.widget<Div>(find.byKey(ValueKey('time-part-1'))).semantics!.properties.onTap!;
    final increase = find.descendant(
      of: find.byKey(const ValueKey('time-increase')),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.onTap != null),
    );
    final oldIncrease = tester.widget<Div>(increase).semantics!.properties.onTap!;
    await tester.pumpWidget(scene(disabled: true));
    await tester.pumpAndSettle();
    expect(await pending, isNull);
    oldPart();
    oldIncrease();
    expect(await key.currentState!.open(), isNull);
    await tester.pumpWidget(scene(readOnly: true));
    expect(await key.currentState!.open(), isNull);
    await tester.pumpWidget(scene(empty: true));
    await tester.pumpAndSettle();
    expect(key.currentState!.hasCandidates, false);
    expect(tester.widget<Div>(trigger).disabled, true);
    expect(await key.currentState!.open(), isNull);
    expect(tester.takeException(), isNull);
  });
}
