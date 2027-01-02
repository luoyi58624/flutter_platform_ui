import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

class const _CountedMark({required super.value}) extends SliderMark {
  static int reads = 0;

  @override
  double get value {
    reads++;
    return super.value;
  }
}

void main() {
  final first = find.byKey(const ValueKey('slider-thumb-0'));
  final last = find.byKey(const ValueKey('slider-thumb-1'));

  Future<void> show(WidgetTester tester, Widget slider, {TextDirection direction = .ltr, bool vertical = false}) =>
      tester.pumpWidget(
        App(
          child: ElTestApp(
            home: Center(
              child: Directionality(
                textDirection: direction,
                child: SizedBox(width: vertical ? 44 : 220, height: vertical ? 220 : null, child: slider),
              ),
            ),
          ),
        ),
      );

  testWidgets('默认轨道和端点跟随进度与指定颜色，空外观仍可交给外层绘制', (tester) async {
    const accent = Color(0xff087565);
    await show(
      tester,
      const Slider<double>(
        value: 25,
        style: .new(vars: {Tokens.slider: SliderThemeData(color: accent)}),
      ),
    );
    final fill = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == accent);
    final thumb = find.byWidgetPredicate((w) => w is Div && w.style?.border?.borderTop.borderColor == accent);
    expect(tester.getSize(fill).width, 50);
    expect(tester.getRect(fill).centerRight, tester.getCenter(thumb));
    await show(
      tester,
      const Div(
        style: .new(vars: {ThemeType.primary: accent}),
        child: Slider<double>(value: 50),
      ),
    );
    expect(tester.getSize(fill).width, 100);
    expect(tester.getRect(fill).centerRight, tester.getCenter(thumb));
    await show(
      tester,
      Slider<double>(
        value: 25,
        style: .new(vars: {Tokens.slider: SliderThemeData(builder: (_, _) => const .new())}),
      ),
    );
    expect(fill, findsNothing);
    expect(thumb, findsNothing);
    expect(first, findsOneWidget);
  });

  testWidgets('区间滑块只为键盘落点亮环，鼠标收环不失焦，换绑后不再监听旧节点', (tester) async {
    final key = GlobalKey<SliderState<List<double>>>();
    final start = FocusNode(), next = FocusNode();
    addTearDown(start.dispose);
    addTearDown(next.dispose);
    Widget slider(FocusNode node) => Slider<List<double>>.range(key: key, focusNode: node, value: const [20, 60]);
    await show(tester, slider(start));
    final state = key.currentState!;
    // 端点是视觉与语义标记；命中由轨道统一接收。
    await tester.tapAt(tester.getCenter(first), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(start.hasPrimaryFocus, isTrue);
    expect(state.isThumbFocused(0), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(state.isThumbFocused(0), isFalse);
    expect(state.isThumbFocused(1), isTrue);
    await show(tester, slider(next));
    expect(state.isThumbFocused(1), isTrue, reason: '换绑起点不应收起终点的焦点环');
    await show(tester, slider(start));
    FocusUtil.requestFocus(start, reason: .keyboard);
    await tester.pumpAndSettle();
    expect(state.isThumbFocused(0), isTrue);
    expect(state.isThumbFocused(1), isFalse);
    await tester.tapAt(const Offset(5, 5), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(start.hasPrimaryFocus, isTrue);
    expect(state.isThumbFocused(0), isFalse);
    await show(tester, slider(next));
    FocusUtil.requestFocus(next, reason: .keyboard);
    await tester.pumpAndSettle();
    expect(next.hasPrimaryFocus, isTrue);
    expect(state.isThumbFocused(0), isTrue);
  });

  testWidgets('只移动一次就松手：绝对滑块在胜出当帧追到指针，松手不重复写入', (tester) async {
    for (final (kind, direction, vertical, delta) in [
      (PointerDeviceKind.mouse, TextDirection.ltr, false, const Offset(40, 0)),
      (PointerDeviceKind.touch, TextDirection.rtl, false, const Offset(-40, 0)),
      (PointerDeviceKind.touch, TextDirection.ltr, true, const Offset(0, -40)),
    ]) {
      final changes = <double>[], ends = <double>[];
      final model = ValueNotifier(20.0);
      addTearDown(model.dispose);
      await show(
        tester,
        Slider<double>(
          key: UniqueKey(),
          modelValue: model,
          orientation: vertical ? .vertical : .horizontal,
          onChanged: changes.add,
          onChangeEnd: ends.add,
        ),
        direction: direction,
        vertical: vertical,
      );
      final start = tester.getCenter(first);
      final drag = await tester.startGesture(start, kind: kind);
      await drag.moveBy(delta);
      await tester.pump();
      expect(changes.single, closeTo(40, 1));
      expect(ends, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(changes, hasLength(1));
      expect(ends, changes);
      expect((tester.getCenter(first) - start - delta).distance, lessThan(1));
    }
  });

  testWidgets('受控拖动报告吸附后的请求及结束值，不覆盖外部值，同帧拖回也报告', (tester) async {
    final changes = <double>[], ends = <double>[];
    final key = GlobalKey<SliderState<double>>();
    Widget field(double value, {bool delayed = false}) => Slider<double>(
      key: key,
      value: value,
      step: 10,
      commitOnEnd: delayed,
      onChanged: changes.add,
      onChangeEnd: ends.add,
    );
    await show(tester, field(20));
    final state = key.currentState!;
    state
      ..beginChange(0)
      ..updateChange(49)
      ..updateChange(21)
      ..endChange();
    expect(changes, [50, 20]);
    expect(ends, [20]);
    expect(state.value, 20);
    await show(tester, field(20, delayed: true));
    state.adjust(0, 71);
    expect(changes, [50, 20, 70]);
    expect(ends, [20, 70]);
    expect(state.value, 20);
    await show(tester, field(70, delayed: true));
    expect(state.value, 70);
    expect(changes, [50, 20, 70]);
  });

  testWidgets('单值拖动先预览，取消不提交，松手只通知一次', (tester) async {
    final model = ValueNotifier(20.0);
    addTearDown(model.dispose);
    final changes = <double>[], ends = <double>[];
    final key = GlobalKey<SliderState<double>>();
    await show(
      tester,
      Slider<double>(
        key: key,
        modelValue: model,
        step: 10,
        commitOnEnd: true,
        onChanged: changes.add,
        onChangeEnd: ends.add,
        style: .new(
          vars: {
            Tokens.slider: SliderThemeData(
              builder: (_, state) => .new(valueLabelBuilder: (_, _, text) => Text(text, key: ValueKey(text))),
            ),
          },
        ),
      ),
    );
    final start = tester.getCenter(first);
    for (final cancel in [true, false]) {
      final drag = await tester.startGesture(start);
      await drag.moveBy(const Offset(25, 0));
      await drag.moveBy(const Offset(90, 0));
      await tester.pump();
      expect(key.currentState!.previewValue, 80);
      expect(find.byKey(const ValueKey('80')), findsOneWidget);
      expect(model.value, 20);
      expect(changes, isEmpty);
      if (cancel) {
        await drag.cancel();
      } else {
        await drag.up();
      }
      await tester.pumpAndSettle();
      expect(model.value, cancel ? 20 : 80);
      expect(changes, cancel ? isEmpty : [80]);
      expect(ends, changes);
      expect(key.currentState!.changing, isFalse);
    }
  });

  testWidgets('区间跨过另一端后持续拖动同一滑块，禁止交换时停在交点', (tester) async {
    for (final locked in [false, true]) {
      final key = GlobalKey<SliderState<List<double>>>();
      final range = ValueNotifier<List<double>>([20, 60]);
      addTearDown(range.dispose);
      await show(tester, Slider<List<double>>.range(key: key, modelValue: range, step: 10, disableSwap: locked));
      final drag = await tester.startGesture(tester.getCenter(first), kind: PointerDeviceKind.mouse);
      await drag.moveBy(const Offset(25, 0));
      await drag.moveBy(const Offset(57, 0));
      await tester.pump();
      expect(key.currentState!.value, [60, 60]);
      expect(key.currentState!.activeThumbIndex, locked ? 0 : 1);
      await drag.moveBy(const Offset(38, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(key.currentState!.value, locked ? [60, 60] : [60, 80]);
      expect(tester.getCenter(last).dx - tester.getCenter(first).dx, locked ? 0 : 40);
    }
  });

  testWidgets('父级指定更大的厚度时，轨道、选中段和两个端点仍然共线', (tester) async {
    const fill = ValueKey('fill');
    for (final vertical in [false, true]) {
      await tester.pumpWidget(
        App(
          child: ElTestApp(
            home: Center(
              child: Directionality(
                textDirection: .rtl,
                child: SizedBox(
                  width: vertical ? 80 : 220,
                  height: vertical ? 220 : 80,
                  child: Slider<List<double>>.range(
                    value: const [20, 80],
                    orientation: vertical ? .vertical : .horizontal,
                    style: .new(
                      vars: {
                        Tokens.slider: SliderThemeData(
                          builder: (_, _) => const .new(fill: SizedBox(key: fill)),
                        ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final segment = tester.getRect(find.byKey(fill));
      expect(tester.getCenter(first), vertical ? segment.bottomCenter : segment.centerRight);
      expect(tester.getCenter(last), vertical ? segment.topCenter : segment.centerLeft);
    }
  });

  testWidgets('RTL 下轨道与键盘方向都反转，末档不足一步仍能回到上一档', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    await show(tester, Slider<double>(key: key, max: 1, step: .3, marks: true), direction: .rtl);
    expect(key.currentState!.marks.map((mark) => mark.value), [0, .3, .6, .9, 1]);
    final rect = tester.getRect(find.byKey(key));
    expect(tester.getCenter(first).dx, rect.right - 10);
    await tester.tapAt(rect.centerLeft + const Offset(10, 0));
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(key.currentState!.value, .9);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(key.currentState!.value, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(key.currentState!.value, 0);
  });

  testWidgets('竖直方向从下往上，显式刻度过滤、排序和去重，读屏按刻度调节', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    await show(
      tester,
      Slider<double>(
        key: key,
        orientation: .vertical,
        valueLabelFormat: (value, _) => '${value.round()}°',
        marks: const [
          SliderMark(value: 80),
          SliderMark(value: 20),
          SliderMark(value: 20),
          SliderMark(value: -1),
          SliderMark(value: 50),
        ],
      ),
      vertical: true,
    );
    expect(key.currentState!.marks.map((m) => m.value), [20, 50, 80]);
    final rect = tester.getRect(find.byKey(key));
    expect(tester.getCenter(first).dy, rect.bottom - 50);
    await tester.tapAt(rect.topCenter + const Offset(0, 10));
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 80);
    final node = tester.getSemantics(find.byKey(key));
    expect(node.getSemanticsData().value, '80°');
    expect(node.getSemanticsData().decreasedValue, '50°');
    node.owner!.performAction(node.id, SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 50);
    expect(tester.getCenter(first), rect.center);
  });

  testWidgets('十进制中点选较大值，刚好低于中点仍选较小值', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    for (final custom in [false, true]) {
      await show(
        tester,
        Slider<double>(
          key: key,
          max: .375,
          step: custom ? null : .1,
          marks: custom
              ? const <SliderMark>[.new(value: .1), .new(value: .2), .new(value: .3), .new(value: .375)]
              : false,
        ),
      );
      final state = key.currentState!;
      state.setValue(.14999999999999997);
      expect(state.value, .1);
      state.setValue(.15);
      expect(state.value, .2);
      state.setValue(.33749);
      expect(state.value, .3);
      state.setValue(.3375);
      expect(state.value, .375);
    }
  });

  testWidgets('读屏调节可连续提交，换绑或卸载后旧动作不再写入', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final a = ValueNotifier(2.0), b = ValueNotifier(4.0);
    Widget field(ValueNotifier<double> model) => Slider<double>(key: key, step: 1, modelValue: model);
    VoidCallback increase() => tester
        .widgetList<Div>(find.byType(Div))
        .map((div) => div.semantics?.properties.onIncrease)
        .whereType<VoidCallback>()
        .single;
    await show(tester, field(a));
    final previous = increase();
    previous();
    previous();
    expect(a.value, 4);
    await show(tester, field(b));
    previous();
    final current = increase();
    await tester.pumpWidget(const SizedBox());
    current();
    expect(b.value, 4);
    a.dispose();
    b.dispose();
  });

  testWidgets('密集刻度只查找相邻值，等距向上吸附，更新刻度时重新检查标签', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    await show(
      tester,
      Slider<double>(
        key: key,
        max: 2048,
        commitOnEnd: true,
        marks: [for (var i = 1; i <= 1024; i++) _CountedMark(value: i * 2.0)],
      ),
    );
    final state = key.currentState!;
    expect(state.value, 2);
    state.beginChange(0);
    _CountedMark.reads = 0;
    state.updateChange(1025);
    expect(state.previewValue, 1026);
    expect(_CountedMark.reads, lessThan(20));
    state.updateChange(1024.9);
    expect(state.previewValue, 1024);
    state.endChange();
    await show(
      tester,
      Slider<double>(
        key: key,
        marks: const [SliderMark(value: 20, label: '刻度')],
      ),
    );
    expect(find.byWidgetPredicate((widget) => widget is Div && widget.child == '刻度'), findsOneWidget);
    expect(state.value, 20);
  });

  testWidgets('相对拖动不跳到落点，第二个触点取消预览', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    await show(tester, Slider<double>(key: key, value: 10, relativeDrag: true, commitOnEnd: true));
    final drag = await tester.startGesture(tester.getCenter(find.byKey(key)));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(key.currentState!.previewValue, inInclusiveRange(30, 43));
    final second = await tester.startGesture(const Offset(30, 30));
    await drag.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(key.currentState!.changing, isFalse);
    expect(key.currentState!.value, 10);
  });

  testWidgets('表单回填整数区间，交互写回浮点数，重置不再触发回调', (tester) async {
    final model = <String, dynamic>{
      'range': [91, 8],
    };
    final changes = <List<double>>[];
    final key = GlobalKey<SliderState<List<double>>>();
    final form = GlobalKey<FormState>();
    await show(
      tester,
      Form(
        key: form,
        model: model,
        child: FormItem(
          prop: 'range',
          child: Slider<List<double>>.range(key: key, step: 5, onChanged: changes.add),
        ),
      ),
    );
    expect(key.currentState!.value, [10, 90]);
    key.currentState!.adjust(0, 33);
    expect(model['range'], [35, 90]);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.value, [10, 90]);
    expect(changes, [
      [35, 90],
    ]);
  });

  testWidgets('外部模型写入同一档不重复通知，真正改值后松手不能覆盖新值', (tester) async {
    final model = ValueNotifier(20.0);
    addTearDown(model.dispose);
    final changes = <double>[];
    final key = GlobalKey<SliderState<double>>();
    await show(
      tester,
      Slider<double>(key: key, modelValue: model, step: 10, commitOnEnd: true, onChanged: changes.add),
    );
    final state = key.currentState!;
    final drag = await tester.startGesture(tester.getCenter(first));
    await drag.moveBy(const .new(80, 0));
    await tester.pump();
    expect(state.previewValue, 60);
    model.value = 21;
    expect(changes, isEmpty);
    expect(state.previewValue, 60);
    model.value = 82;
    expect(state.changing, isFalse);
    await drag.up();
    await tester.pumpAndSettle();
    expect(state.value, 80);
    expect(model.value, 82);
    expect(changes, [80]);
  });

  testWidgets('更换步长不写回模型，小数刻度不重复追加终点', (tester) async {
    final model = ValueNotifier(0.26);
    addTearDown(model.dispose);
    final key = GlobalKey<SliderState<double>>();
    Widget slider(double step) => Slider<double>(key: key, modelValue: model, max: .6, step: step, marks: true);
    await show(tester, slider(.1));
    expect(key.currentState!.value, .3);
    expect(key.currentState!.marks.map((mark) => mark.value), [0, .1, .2, .3, .4, .5, .6]);
    await show(tester, slider(.2));
    expect(key.currentState!.value, .2);
    expect(model.value, .26);
  });

  testWidgets('禁用、空刻度与零长度区间都不能交互', (tester) async {
    for (final slider in const [
      Slider<double>(disabled: true),
      Slider<double>(marks: <SliderMark>[]),
      Slider<double>(max: 0),
    ]) {
      await show(tester, slider);
      final state = tester.state<SliderState<double>>(find.byWidget(slider));
      await tester.tap(find.byWidget(slider), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(state.adjust(0, 50), isFalse);
      expect(state.value, 0);
      expect(state.changing, isFalse);
    }
  });
}
