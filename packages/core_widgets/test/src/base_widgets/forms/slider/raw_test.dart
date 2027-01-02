import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  final slider = find.byType(Slider<double>);

  testWidgets('自绘层只使用声明的尺寸和样式，不读取预设、自动排版刻度文字或插值', (tester) async {
    final model = ValueNotifier(25.0);
    addTearDown(model.dispose);
    const rail = SizedBox(key: ValueKey('rail'));
    const fill = SizedBox(key: ValueKey('fill'));
    const buffer = SizedBox(key: ValueKey('buffer'));
    const thumb = SizedBox(key: ValueKey('thumb'));
    const label = SizedBox(key: ValueKey('caption'));
    const tick = SizedBox.square(dimension: 2);
    final preset = SliderThemeData(height: 88, trackHeight: 32, builder: (_, _) => fail('不应读取滑块预设'));
    await tester.pumpWidget(
      Center(
        child: Div(
          style: .new(vars: {Tokens.slider: preset}),
          child: Slider<double>.raw(
            modelValue: model,
            trackHeight: 6,
            step: 5,
            buffer: 65,
            valueLabelDisplay: .on,
            valueLabelFormat: (value, _) => '${value.round()}%',
            marks: const <SliderMark>[.new(value: 25, label: label)],
            style: .new(width: 212, vars: {Tokens.slider: preset}),
            builder: (_, _) => .new(
              rail: rail,
              fill: fill,
              buffer: buffer,
              thumbSize: 12,
              thumbBuilder: (_, _) => thumb,
              valueLabelBuilder: (_, _, text) => SizedBox(key: ValueKey(text)),
              markBuilder: (_, mark, _) {
                expect(mark.label, same(label));
                return tick;
              },
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(slider), const Size(212, 12));
    expect(tester.getSize(find.byWidget(rail)), const Size(200, 6));
    expect(tester.getSize(find.byWidget(buffer)), const Size(130, 6));
    expect(tester.getSize(find.byWidget(fill)), const Size(50, 6));
    expect(tester.getCenter(find.byWidget(thumb)), tester.getCenter(find.byWidget(tick)));
    expect(find.byWidget(label), findsNothing);
    expect(find.byKey(const ValueKey('25%')), findsOneWidget);
    model.value = 75;
    await tester.pump();
    expect(tester.getSize(find.byWidget(fill)).width, 150);
    expect(find.byKey(const ValueKey('75%')), findsOneWidget);
    expect(tester.getRect(find.byWidget(fill)).centerRight, tester.getCenter(find.byWidget(thumb)));
  });

  testWidgets('空绘制层不需要 App，刻度吸附、焦点、读屏和禁用仍可用', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <double>[];
    Widget page({bool disabled = false}) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: SizedBox(
          width: 220,
          child: Slider<double>.raw(
            focusNode: focus,
            disabled: disabled,
            marks: const <SliderMark>[.new(value: 0), .new(value: 35), .new(value: 100)],
            valueLabelFormat: (v, _) => '${v.round()}%',
            onChanged: changes.add,
            builder: (_, _) => const .new(),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page());
    final surface = tester.renderObject<RenderDiv>(slider);
    expect(tester.widget<Div>(find.byType(Div)).style, isNull);
    expect(surface.semantics!.properties.increasedValue, '35%');
    surface.semantics!.properties.onIncrease!();
    await tester.pump();
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(surface.semantics!.properties.value, '100%');
    await tester.tap(slider);
    await tester.pump();
    expect(changes, [35, 100, 35]);
    await tester.pumpWidget(page(disabled: true));
    expect(surface.semantics!.properties.onIncrease, isNull);
    expect(surface.semantics!.properties.onDecrease, isNull);
  });

  testWidgets('自绘区间保持两端独立焦点，拖动不穿越且只在松手时提交', (tester) async {
    final range = ValueNotifier<List<double>>([20, 60]);
    addTearDown(range.dispose);
    final key = GlobalKey<SliderState<List<double>>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <List<double>>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 220,
            child: Slider<List<double>>.rawRange(
              key: key,
              focusNode: focus,
              modelValue: range,
              step: 10,
              disableSwap: true,
              commitOnEnd: true,
              onChanged: changes.add,
              builder: (_, _) => .new(thumbBuilder: (_, index) => SizedBox(key: ValueKey(index))),
            ),
          ),
        ),
      ),
    );
    final state = key.currentState!;
    final start = tester.getCenter(find.byKey(const ValueKey(0)));
    final drag = await tester.startGesture(start);
    await drag.moveBy(const .new(130, 0));
    await tester.pump();
    expect(state.previewValue, [60, 60]);
    expect(state.value, [20, 60]);
    expect(changes, isEmpty);
    await drag.up();
    await tester.pump();
    expect(changes, [
      [60, 60],
    ]);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(state.value, [50, 60]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(state.value, [50, 70]);
  });

  testWidgets('切换构造保留焦点和已提交值，丢弃拖动预览，恢复预设及标签留白', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    const marks = <SliderMark>[.new(value: 50, label: '中点')];
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '中点');
    Widget page(bool raw) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: Div(
          style: const Components().style,
          child: raw
              ? Slider<double>.raw(
                  key: key,
                  focusNode: focus,
                  marks: marks,
                  step: 10,
                  commitOnEnd: true,
                  builder: (_, _) => const .new(thumbSize: 14),
                )
              : Slider<double>(key: key, focusNode: focus, marks: marks, step: 10, commitOnEnd: true),
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    final state = key.currentState!;
    final height = tester.getSize(slider).height;
    expect(label, findsOneWidget);
    await tester.tapAt(tester.getCenter(slider));
    focus.requestFocus();
    await tester.pump();
    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(key.currentState, same(state));
    expect(state.value, 50);
    expect(label, findsNothing);
    expect(tester.getSize(slider).height, 14);
    state.beginChange(0);
    state.updateChange(90);
    expect(state.previewValue, 90);
    await tester.pumpWidget(page(false));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(key.currentState, same(state));
    expect(state.value, 50);
    expect(state.previewValue, 50);
    expect(label, findsOneWidget);
    expect(tester.getSize(slider).height, height);
  });
}
