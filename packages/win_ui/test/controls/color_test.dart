import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  const red = Color(0xffff0000), blue = Color(0xff0000ff);
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
  Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  for (final rtl in [false, true]) {
    testWidgets('色板按实际列宽折行，方向键和 Home/End 漫游，确认后才提交 RTL=$rtl', (t) async {
      const colors = WinColorPalette.accents;
      final hits = <Color>[];
      Color selected = colors.first;
      await t.pumpWidget(
        WinStage.build(
          SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, set) => WinColorPalette(
                value: selected,
                autofocus: true,
                onChanged: (next) => set(() {
                  hits.add(next);
                  selected = next;
                }),
              ),
            ),
          ),
          width: 152,
          rtl: rtl,
        ),
      );
      await t.pumpAndSettle();
      final swatches = find.byType(Tooltip);
      expect(swatches, findsNWidgets(48));
      expect(t.getSize(swatches.first), const Size(48, 48));
      expect(t.getCenter(swatches.at(3)).dy - t.getCenter(swatches.first).dy, 50);
      await press(t, .arrowDown);
      await press(t, rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight);
      expect(hits, isEmpty);
      await press(t, .enter);
      expect(hits, [colors[4]]);
      await press(t, .end);
      await press(t, .space);
      expect(swatches.last.hitTestable(), findsOne);
      expect(hits.last, colors.last);
      await press(t, .home);
      await t.tap(swatches.at(1));
      await t.pumpAndSettle();
      expect(hits.last, colors[1]);
      expect(hits.length, 3);
    });
  }

  testWidgets('色板漫游只构建新旧落点，重新传入配置时刷新自定义标签', (t) async {
    var calls = 0;
    var prefix = '颜色';
    String label(Color color) {
      calls++;
      return '$prefix ${color.toHex().toUpperCase()}';
    }

    Widget page() => WinStage.build(
      WinColorPalette(value: WinColorPalette.accents.first, autofocus: true, label: label, onChanged: (_) {}),
      width: 410,
    );
    await t.pumpWidget(page());
    await t.pumpAndSettle();
    final last = find.byType(Tooltip).last;
    final untouched = t.widget<Tooltip>(last);
    calls = 0;
    await press(t, .arrowRight);
    expect(calls, inInclusiveRange(1, 2));
    expect(t.widget<Tooltip>(last), same(untouched));
    prefix = '强调色';
    await t.pumpWidget(page());
    expect(t.widget<Tooltip>(last).message, startsWith('强调色 '));
  });

  testWidgets('色板重排、缩短或卸载后，旧读屏命令不能误选新颜色', (t) async {
    final hits = <Color>[];
    Widget page(List<Color> colors) => WinStage.build(WinColorPalette(value: red, colors: colors, onChanged: hits.add));
    await t.pumpWidget(page([red, blue]));
    final match = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '#0000FF');
    final select = t.widget<Div>(match).semantics!.properties.onTap!;
    await t.pumpWidget(page([red, const .new(0xff00ff00)]));
    select();
    expect(hits, isEmpty);
    await t.pumpWidget(page([red]));
    select();
    await t.pumpWidget(const SizedBox.shrink());
    select();
    expect(hits, isEmpty);
  });

  testWidgets('自定义颜色保留未完成十六进制草稿，RGB、光谱、方向键与外部值同步且不重复通知', (t) async {
    Color selected = red;
    final hits = <int>[], valid = <bool>[];
    Widget view() => WinStage.build(
      StatefulBuilder(
        builder: (context, set) => WinColorPicker(
          value: selected,
          onChanged: (color) => set(() {
            selected = color;
            hits.add(color.toARGB32());
          }),
          onValidityChanged: valid.add,
        ),
      ),
      width: 370,
      fluent: true,
    );
    await t.pumpWidget(view());
    await t.pumpAndSettle();
    final hex = find.byType(Input);
    String text() => t.state<InputState>(hex).text;
    final numbers = find.byType(InputNumber);
    expect(text(), '#FF0000');
    await t.tap(hex);
    await t.pumpAndSettle();
    t.testTextInput.enterText('#zz');
    await t.pumpAndSettle();
    expect(valid, [false]);
    expect(hits, isEmpty);
    expect(text(), '#zz');
    t.testTextInput.enterText('0000ff');
    await t.pumpAndSettle();
    expect(valid, [false, true]);
    expect(selected, blue);
    expect(t.widget<InputNumber>(numbers.last).modelValue!.value, 255);
    expect(hits.length, 1);
    await t.tapAt(t.getTopLeft(numbers.first) + const Offset(28, 15));
    await t.pumpAndSettle();
    t.testTextInput.enterText('128');
    await t.pumpAndSettle();
    expect(text(), '#8000FF');
    expect(hits.length, 2);
    final plane = find.byType(WinColorSpectrum);
    final rect = t.getRect(plane);
    await t.tapAt(rect.topLeft + Offset(rect.width / 3, 1));
    await t.pumpAndSettle();
    expect(selected.g, closeTo(1, .01));
    expect(selected.r, lessThan(.01));
    await press(t, .arrowRight);
    expect(selected.b, greaterThan(.01));
    await t.dragFrom(rect.center, Offset(rect.width * .42, rect.height * .45));
    await t.pumpAndSettle();
    expect(HSVColor.fromColor(selected).saturation, lessThan(.12));
    final count = hits.length;
    selected = red;
    await t.pumpWidget(view());
    await t.pumpAndSettle();
    expect(hits.length, count);
    expect(text(), '#FF0000');
  });

  testWidgets('颜色对话框取消不回写，非法草稿禁止完成，带透明度提交准确的 ARGB', (t) async {
    final values = <Color?>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => Button(
            onTap: (_) async => values.add(await WinColorPicker.show(context, initial: blue, alpha: true)),
            child: '选择',
          ),
        ),
        dark: true,
      ),
    );
    await t.tap(button('选择'));
    await t.pumpAndSettle();
    await press(t, .escape);
    expect(values, [null]);
    await t.tap(button('选择'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Input));
    await t.pumpAndSettle();
    t.testTextInput.enterText('F103');
    await t.pumpAndSettle();
    expect(t.widget<Button>(button('完成')).disabled, isTrue);
    t.testTextInput.enterText('#803CAAEF');
    await t.pumpAndSettle();
    await t.tap(button('完成'));
    await t.pumpAndSettle();
    expect(values.length, 2);
    expect(values.last!.toARGB32(), 0x803caaef);
  });
}
