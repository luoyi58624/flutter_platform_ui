import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  for (final ratio in [1.0, 1.25, 1.75, 2.0]) {
    testWidgets('经典编辑器 ${ratio}x 常态、只读、禁用、悬停、聚焦及错误边框只占一个物理像素', (t) async {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(320, 192) * ratio;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await t.pumpWidget(
        WinStage.build(
          Align(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: key,
              child: Column(
                mainAxisSize: .min,
                children: [
                  Input(focusNode: focus),
                  const Input(readOnly: true),
                  const Input(disabled: true),
                  const Input(themeData: WinInputThemeData(error: true)),
                  const InputNumber(value: 5, readOnly: true),
                  const Input(readOnly: true, style: .new(bgColor: .new(0xffeeeeff))),
                ],
              ),
            ),
          ),
          width: 320,
        ),
      );
      await t.pumpAndSettle();
      final height = (24 * ratio).round();
      final image = await Pixels.read(t, key);
      for (final row in [0, 1, 4]) {
        image.check(0, row * height + 7, 0x7a7a7a);
        image.check(1, row * height + 7, row == 0 ? 0xffffff : 0xf0f0f0);
      }
      image.check(0, 2 * height + 7, 0xcccccc);
      image.check(1, 2 * height + 7, 0xf0f0f0);
      image.check(0, 3 * height + 7, 0xbf2727);
      image.check(1, 5 * height + 7, 0xeeeeff);

      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: const .new(200, 180));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(const .new(140, 12));
      await t.pumpAndSettle();
      (await Pixels.read(t, key)).check(0, 7, 0x171717);
      focus.requestFocus();
      await t.pumpAndSettle();
      final active = await Pixels.read(t, key);
      active.check(0, 7, 0x0078d7);
      active.check(1, 7, 0xffffff);
      await mouse.moveTo(const .new(140, 84));
      await t.pumpAndSettle();
      (await Pixels.read(t, key)).check(0, 3 * height + 7, 0xbf2727);
    });
  }

  testWidgets('拖选和继续输入复用清除按钮；改变局部配色、只读状态或分组后使用新配置', (t) async {
    final input = GlobalKey<InputState>();
    final clear = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '清除');
    final model = ValueNotifier('abcdef');
    addTearDown(model.dispose);
    Future<void> build({bool readOnly = false, Color? ink, Object? group}) async {
      await t.pumpWidget(
        WinStage.build(
          Input(
            key: input,
            autofocus: true,
            readOnly: readOnly,
            modelValue: model,
            themeData: WinInputThemeData(clearable: true),
            tapRegionGroupId: group,
            style: ink == null ? null : .new(color: ink),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await build();
    final first = t.widget(clear);
    final editor = input.currentState!;
    editor.setSelection(const .new(baseOffset: 2, extentOffset: 5));
    await t.pumpAndSettle();
    expect(t.widget(clear), same(first));
    editor.insertText('o');
    await t.pumpAndSettle();
    expect(t.widget(clear), same(first));
    expect(model.value, 'abof');
    const color = Color(0xffaabbcc);
    final group = Object();
    await build(ink: color, group: group);
    expect(t.widget<WinIcon>(find.byType(WinIcon)).color, color);
    expect(
      find.ancestor(of: clear, matching: find.byWidgetPredicate((w) => w is TapRegion && w.groupId == group)),
      findsWidgets,
    );
    await build(readOnly: true);
    expect(clear, findsNothing);
    await build();
    await t.tap(clear);
    await t.pumpAndSettle();
    expect(model.value, isEmpty);
    expect(clear, findsNothing);
    expect(editor.undo(), isTrue);
    await t.pumpAndSettle();
    expect(clear, findsOneWidget);
    expect(model.value, 'abof');
  });

  testWidgets('日期和时间的禁用文字、图标同色，空时间范围与只读面板保持各自的状态', (t) async {
    await t.pumpWidget(
      WinStage.build(
        Column(
          children: [
            DatePicker(disabled: true, value: DateTime(2026, 5, 3)),
            TimePicker(min: const .new(minutes: 12), max: const .new(minutes: 14), minuteStep: 5),
            DatePicker(readOnly: true, value: DateTime(2026, 5, 4)),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    const ink = Color(0xff6d6d6d);
    for (final target in [find.byType(DatePicker).first, find.byType(TimePicker)]) {
      final title = t.widget<Text>(find.descendant(of: target, matching: find.byType(Text)));
      final icon = t.widget<WinIcon>(find.descendant(of: target, matching: find.byType(WinIcon)));
      expect(title.style!.color, ink);
      expect(title.style!.fontFamily, isNull);
      expect(title.style!.fontFamilyFallback, isNull);
      expect(icon.color, ink);
    }
    final active = t.widget<Text>(find.descendant(of: find.byType(DatePicker).last, matching: find.byType(Text)));
    expect(active.style!.color, const Color(0xff000000));
    await t.tap(find.byType(DatePicker).last);
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsNothing);
  });

  testWidgets('清除的旧读屏回调在只读、禁用或卸载后不能写回', (tester) async {
    final model = ValueNotifier('草稿');
    addTearDown(model.dispose);
    Widget field({bool readOnly = false, bool disabled = false}) => WinStage.build(
      Input(
        modelValue: model,
        autofocus: true,
        readOnly: readOnly,
        disabled: disabled,
        themeData: const WinInputThemeData(clearable: true),
      ),
    );
    await tester.pumpWidget(field());
    await tester.pumpAndSettle();
    final clear = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '清除');
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(model.value, isEmpty);
    model.value = '草稿';
    await tester.pumpAndSettle();
    final action = tester.widget<Div>(clear).semantics!.properties.onTap!;
    for (final next in [field(readOnly: true), field(disabled: true), const SizedBox.shrink()]) {
      await tester.pumpWidget(next);
      action();
      await tester.pump();
      expect(model.value, '草稿');
    }
  });
}
