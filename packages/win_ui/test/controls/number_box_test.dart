import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder press(String label) => find.byWidgetPredicate((w) => w is WinRepeatButton && w.semanticLabel == label);
  for (final fluent in [true, false]) {
    testWidgets('数值编辑器共用精度约束，键盘与按住按钮步进、取消不丢焦点，现代布局=$fluent', (t) async {
      final model = ValueNotifier<num?>(1);
      final focus = FocusNode();
      addTearDown(model.dispose);
      addTearDown(focus.dispose);
      final values = <num?>[];
      await t.pumpWidget(
        WinStage.build(
          WinNumberBox(
            modelValue: model,
            focusNode: focus,
            min: 0,
            max: 4,
            precision: 1,
            step: .2,
            onChanged: values.add,
          ),
          width: 140,
          dark: fluent,
          fluent: fluent,
        ),
      );
      await t.pumpAndSettle();
      final box = find.byType(WinNumberBox);
      expect(t.getSize(box), Size(140, fluent ? 32 : 24));
      final up = press('增加'), down = press('减少');
      if (fluent) {
        expect(t.getCenter(up).dx, greaterThan(t.getCenter(down).dx));
      } else {
        expect(t.getCenter(up).dy, lessThan(t.getCenter(down).dy));
      }
      await t.tap(up);
      await t.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(values, [1.2]);
      await t.sendKeyEvent(.arrowUp);
      await t.pumpAndSettle();
      expect(model.value, 1.4);
      final pointer = await t.startGesture(t.getCenter(up), kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 430));
      await t.pump(const Duration(milliseconds: 160));
      expect(model.value, 2.0);
      await pointer.up();
      await t.pumpAndSettle();
      expect(model.value, 2.0);
      final cancel = await t.startGesture(t.getCenter(down), kind: PointerDeviceKind.touch);
      await t.pump(const Duration(milliseconds: 444));
      await cancel.cancel();
      await t.pump(const Duration(seconds: 1));
      expect(model.value, 1.8);
      t.testTextInput.enterText('7.51');
      await t.pumpAndSettle();
      expect(model.value, 7.51);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(model.value, 4);
      expect(t.widget<WinRepeatButton>(up).onPressed, isNull);
      expect(t.widget<WinRepeatButton>(down).onPressed, isNotNull);
    });
  }

  testWidgets('动态窄窗纵向步进、禁用和只读边界，快速重建保留数字草稿', (t) async {
    final updates = <num?>[];
    Widget stage(double width, {bool disabled = false, bool readOnly = false}) => WinStage.build(
      WinNumberBox(value: 2, autofocus: true, onChanged: updates.add, disabled: disabled, readOnly: readOnly),
      width: width,
      fluent: true,
      scale: 1.65,
      rtl: true,
    );
    await t.pumpWidget(stage(92));
    await t.pumpAndSettle();
    final up = press('增加'), down = press('减少');
    expect(t.getCenter(up).dy, lessThan(t.getCenter(down).dy));
    expect(t.getCenter(up).dx, lessThan(t.getCenter(find.byType(WinNumberBox)).dx));
    t.testTextInput.enterText('-');
    await t.pumpAndSettle();
    expect(updates, isEmpty);
    await t.pumpWidget(stage(165));
    await t.pumpAndSettle();
    expect(t.getCenter(up).dy, t.getCenter(down).dy);
    await t.tap(up);
    await t.pumpAndSettle();
    expect(updates, [3]);
    await t.pumpWidget(stage(80, readOnly: true));
    await t.pumpAndSettle();
    expect(t.widget<WinRepeatButton>(up).onPressed, isNull);
    await t.pumpWidget(stage(80, disabled: true));
    await t.pumpAndSettle();
    expect(t.widget<WinRepeatButton>(up).onPressed, isNull);
    await t.pumpWidget(stage(50));
    await t.pumpAndSettle();
    expect(up, findsNothing);
  });

  testWidgets('重复按钮没有吞掉普通点击；中途禁用与销毁后没有遗留定时器', (t) async {
    int count = 0;
    Widget view(bool enabled) =>
        WinStage.build(WinRepeatButton(onPressed: enabled ? () => count++ : null, child: '继续'));
    await t.pumpWidget(view(true));
    await t.pumpAndSettle();
    final button = find.byType(WinRepeatButton);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(count, 1);
    final press = await t.startGesture(t.getCenter(button));
    await t.pump(const Duration(milliseconds: 460));
    expect(count, 2);
    await t.pumpWidget(view(false));
    await t.pump(const Duration(seconds: 1));
    await press.up();
    await t.pumpWidget(view(true));
    await t.pumpAndSettle();
    expect(count, 2);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(count, 3);
    final held = await t.startGesture(t.getCenter(button));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
    await held.up();
    expect(count, 3);
  });
}
