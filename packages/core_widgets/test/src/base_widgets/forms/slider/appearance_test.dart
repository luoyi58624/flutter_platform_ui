import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart' show Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  testWidgets('由外层绘制轨道时跳过空轨道；恢复填充段不重建端点或重置值', (t) async {
    final key = GlobalKey<SliderState<double>>();
    const marker = ValueKey('thumb');
    const fill = ValueKey('fill');
    Widget page(bool show) => App(
      child: ElTestApp(
        home: Center(
          child: SizedBox(
            width: 220,
            child: Slider<double>(
              key: key,
              value: 25,
              style: .new(
                vars: {
                  Tokens.slider: SliderThemeData(
                    builder: (_, _) => .new(
                      fill: show ? const SizedBox(key: fill) : null,
                      thumbBuilder: (_, _) => const SizedBox(key: marker),
                    ),
                  ),
                },
              ),
            ),
          ),
        ),
      ),
    );
    final stacks = find.descendant(of: find.byKey(key), matching: find.byType(Stack));
    await t.pumpWidget(page(false));
    expect(stacks, findsOneWidget);
    final thumb = t.renderObject(find.byKey(marker));
    final origin = t.getCenter(find.byKey(marker));
    await t.pumpWidget(page(true));
    expect(t.getSize(find.byKey(fill)).width, 50);
    expect(t.renderObject(find.byKey(marker)), same(thumb));
    await t.pumpWidget(page(false));
    expect(stacks, findsOneWidget);
    expect(t.getCenter(find.byKey(marker)), origin);
    expect(key.currentState!.value, 25);
  });

  testWidgets('同一控制键从 RTL 横向切到竖向并替换焦点，重建不重入', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page(bool vertical) => App(
      child: ElTestApp(
        home: Directionality(
          textDirection: vertical ? .ltr : .rtl,
          child: Center(
            child: SizedBox(
              width: vertical ? 48 : 240,
              height: vertical ? 240 : null,
              child: Slider<double>(
                key: key,
                focusNode: vertical ? null : focus,
                orientation: vertical ? .vertical : .horizontal,
                value: vertical ? 0 : 3,
                max: vertical ? 100 : 8,
                step: vertical ? null : 1,
                style: .new(vars: {Tokens.slider: SliderThemeData(builder: (context, _) => .new())}),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(key.currentState!.value, 0);
  });
  testWidgets('外观可读取端点提示并控制定位曲线，显示插值不回写模型', (tester) async {
    final model = ValueNotifier(0.0);
    addTearDown(model.dispose);
    final key = GlobalKey<SliderState<double>>();
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: SizedBox(
              width: 220,
              child: Slider<double>(
                key: key,
                modelValue: model,
                valueLabelDisplay: .on,
                valueLabelFormat: (value, _) => '${value.toInt()}元',
                style: .new(
                  vars: {Tokens.slider: SliderThemeData(settleCurve: Curves.linear, builder: (_, _) => .new())},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(key.currentState!.showValueLabel(0), isTrue);
    expect(key.currentState!.valueText(0), '0元');
    expect(() => key.currentState!.showValueLabel(1), throwsRangeError);
    final thumb = find.byKey(ValueKey('slider-thumb-0'));
    final start = tester.getCenter(thumb);
    model.value = 100;
    await tester.pump();
    await tester.pump(Duration(milliseconds: 60));
    expect(tester.getCenter(thumb).dx, closeTo(start.dx + 100, .01));
    expect(model.value, 100);
    expect(key.currentState!.valueText(0), '100元');
    await tester.pumpAndSettle();
  });
}
