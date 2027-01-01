import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  Finder press(String label) => find.byWidgetPredicate((w) => w is WinRepeatButton && w.semanticLabel == label);

  testWidgets('按住现代加号期间缩窄成上下键，旧连发不能掉头扣减', (t) async {
    final value = ValueNotifier<num?>(10);
    final width = ValueNotifier(160.0);
    addTearDown(value.dispose);
    addTearDown(width.dispose);
    await t.pumpWidget(
      WinStage.build(
        ValueListenableBuilder(
          valueListenable: width,
          builder: (_, w, field) => Center(
            child: SizedBox(width: w, child: field),
          ),
          child: InputNumber(modelValue: value),
        ),
        fluent: true,
      ),
    );
    await t.pumpAndSettle();
    final hold = await t.startGesture(t.getCenter(press('增加')));
    await t.pump(const .new(milliseconds: 435));
    expect(value.value, 11);
    width.value = 86;
    await t.pump();
    await t.pump(const .new(milliseconds: 180));
    await hold.up();
    await t.pumpAndSettle();
    expect(value.value, 11);
  });

  testWidgets('编辑数字只在步进能力变化时重建按钮，边界、组字、只读和标题变化及时生效', (t) async {
    final value = ValueNotifier<num?>(2);
    addTearDown(value.dispose);
    Future<void> build({String more = '增加', bool readOnly = false}) async {
      await t.pumpWidget(
        WinStage.build(
          InputNumber(
            modelValue: value,
            min: 0,
            max: 5,
            autofocus: true,
            themeData: WinInputThemeData(increaseLabel: more),
            readOnly: readOnly,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await build();
    WinRepeatButton button(String name) => t.widget<WinRepeatButton>(press(name));
    final first = button('增加');
    value.value = 3;
    await t.pumpAndSettle();
    expect(button('增加'), same(first));
    value.value = 5;
    await t.pumpAndSettle();
    expect(button('增加').onPressed, isNull);
    expect(button('减少').onPressed, isNotNull);
    t.testTextInput.updateEditingValue(
      const .new(text: '4', selection: .collapsed(offset: 1), composing: .new(start: 0, end: 1)),
    );
    await t.pumpAndSettle();
    expect(button('减少').onPressed, isNull);
    t.testTextInput.enterText('4');
    await t.pumpAndSettle();
    expect(button('增加').onPressed, isNotNull);
    expect(button('减少').onPressed, isNotNull);
    await build(more: '向上');
    expect(press('增加'), findsNothing);
    await t.tap(press('向上'));
    await t.pumpAndSettle();
    expect(value.value, 5);
    await build(readOnly: true);
    expect(button('减少').onPressed, isNull);
  });

  for (final ratio in [1.0, 1.75]) {
    testWidgets('经典数值框 ${ratio}x：实体步进三角、禁用、悬停和按下均保持细边', (t) async {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(240, 120) * ratio;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(key: key, child: const InputNumber(value: 0, min: 0, max: 20)),
          width: 240,
          animations: false,
        ),
      );
      await t.pumpAndSettle();
      final origin = t.getTopLeft(find.byKey(key));
      final up = t.getRect(press('增加'));
      final down = t.getRect(press('减少'));
      final left = ((up.left - origin.dx) * ratio).round();
      final x = ((up.center.dx - origin.dx) * ratio).floor();
      final y = ((up.center.dy - origin.dy) * ratio).floor();
      final y2 = ((down.center.dy - origin.dy) * ratio).floor();
      final normal = await Pixels.read(t, key);
      normal.check(left, y, 0xacacac);
      normal.check(left, y2, 0xd9d9d9);
      normal.check(x, y, 0);
      normal.check(x, y2, 0x6d6d6d);
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: const .new(20, 10));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(up.center);
      await t.pumpAndSettle();
      (await Pixels.read(t, key)).check(left, y, 0x7eb4ea);
      await mouse.down(up.center);
      await t.pump(const .new(milliseconds: 160));
      (await Pixels.read(t, key)).check(left, y, 0x569de5);
      await mouse.cancel();
      await t.pumpAndSettle();
    });
  }
  for (final fluent in [true, false]) {
    testWidgets('数值编辑器共用精度约束，键盘与按住按钮步进、取消不丢焦点，现代布局=$fluent', (t) async {
      final model = ValueNotifier<num?>(1);
      final focus = FocusNode();
      addTearDown(model.dispose);
      addTearDown(focus.dispose);
      final values = <num?>[];
      await t.pumpWidget(
        WinStage.build(
          InputNumber(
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
      final box = find.byType(InputNumber);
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
      InputNumber(value: 2, autofocus: true, onChanged: updates.add, disabled: disabled, readOnly: readOnly),
      width: width,
      fluent: true,
      scale: 1.65,
      rtl: true,
    );
    await t.pumpWidget(stage(92));
    await t.pumpAndSettle();
    final up = press('增加'), down = press('减少');
    expect(t.getCenter(up).dy, lessThan(t.getCenter(down).dy));
    expect(t.getCenter(up).dx, lessThan(t.getCenter(find.byType(InputNumber)).dx));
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
