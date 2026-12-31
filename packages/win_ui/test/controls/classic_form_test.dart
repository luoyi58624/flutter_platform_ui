import 'package:core_widgets/cores.dart' show Div, RenderDiv, Text;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  const choices = <SelectOption<int>>[.new(value: 1, label: '按名称'), .new(value: 2, label: '按大小')];
  for (final ratio in [1.0, 1.75]) {
    testWidgets('经典控件 ${ratio}x：按钮和下拉框的细边、悬停、按压、禁用，默认按钮用双像素描边', (t) async {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(400, 240) * ratio;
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
                crossAxisAlignment: .stretch,
                mainAxisSize: .min,
                children: [
                  Button(block: true, focusNode: focus, onTap: (_) {}, child: '应用'),
                  const Button(block: true, child: '已禁用', disabled: true),
                  const WinComboBox<int>(options: choices, value: 1),
                  const WinComboBox<int>(options: choices, value: 1, disabled: true),
                  const WinComboBox<int>(options: choices, value: 1, searchable: true),
                ],
              ),
            ),
          ),
          animations: false,
          width: 400,
        ),
      );
      await t.pumpAndSettle();
      final height = (24 * ratio).round();
      final normal = await Pixels.read(t, key);
      for (final row in [0, 2]) {
        normal.check(0, row * height + 8, 0xadadad);
        normal.check(1, row * height + 8, 0xe1e1e1);
        normal.check(0, (row + 1) * height + 8, 0xbfbfbf);
        normal.check(1, (row + 1) * height + 8, 0xcccccc);
      }
      normal.check(0, 4 * height + 8, 0x7a7a7a);
      normal.check(1, 4 * height + 8, 0xffffff);

      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: const .new(380, 220));
      addTearDown(mouse.removePointer);
      for (final row in [0, 2]) {
        final point = Offset(136, row * 24 + 10);
        await mouse.moveTo(point);
        await t.pumpAndSettle();
        final hot = await Pixels.read(t, key);
        hot.check(0, row * height + 8, 0x0078d7);
        hot.check(1, row * height + 8, 0xe5f1fb);
        await mouse.down(point);
        await t.pumpAndSettle();
        final pressed = await Pixels.read(t, key);
        pressed.check(0, row * height + 8, 0x005499);
        pressed.check(1, row * height + 8, 0xcce4f7);
        await mouse.cancel();
        await mouse.moveTo(const .new(380, 220));
        await t.pumpAndSettle();
      }
      focus.requestFocus();
      await t.pumpAndSettle();
      final active = await Pixels.read(t, key);
      active.check(0, 8, 0x0078d7);
      active.check(1, 8, 0x0078d7);
      active.check(2, 8, 0xe1e1e1);
      expect(t.getSize(find.byType(Button).first), const Size(400, 24));
    });
  }

  testWidgets('分组框和属性标签沿用 Win10 对话框字体，48 高的窄面板不溢出', (t) async {
    await t.pumpWidget(
      WinStage.build(
        const SizedBox(
          height: 48,
          child: WinGroupBox(title: '分组选项', child: SizedBox(height: 12)),
        ),
      ),
    );
    await t.pumpAndSettle();
    final title = t.widget<Text>(find.winText('分组选项'));
    expect(title.style!.fontFamily, isNull);
    expect(title.style!.fontFamilyFallback, isNull);
    expect(title.style!.fontSize, 12);
    expect(t.takeException(), isNull);
  });

  testWidgets('显式覆盖仍优先于经典表面，设置页组合框不继承灰色按钮底色', (t) async {
    const fill = Color(0xffddeedd);
    await t.pumpWidget(
      WinStage.build(
        const Column(
          children: [
            Button(
              style: .new(bgColor: fill),
              child: '新建',
            ),
            WinComboBox<int>(
              options: choices,
              value: 1,
              style: .new(bgColor: fill),
            ),
            WinFluent(child: WinComboBox<int>(options: choices, value: 1)),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    final nodes = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == fill);
    expect(nodes, findsNWidgets(2));
    final render = t.renderObject<RenderDiv>(find.descendant(of: find.byType(Button), matching: nodes));
    expect(render.committedResolvedStyle.box.bgColor, fill);
    final modern = find.descendant(of: find.byType(WinFluent).last, matching: find.byWidgetPredicate((w) => w is Div));
    expect(t.widgetList<Div>(modern).any((w) => w.style?.bgColor == const Color(0xffe1e1e1)), isFalse);
  });
}
