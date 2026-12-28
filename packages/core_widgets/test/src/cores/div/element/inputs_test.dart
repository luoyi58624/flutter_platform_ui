import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/div_test_api.dart';

void main() {
  const red = Color(0xffff0000), green = Color(0xff00ff00), blue = Color(0xff0000ff);
  const plain = Style(width: 80, height: 20);
  const feedback = Style(
    width: 80,
    height: 20,
    onTap: .new(bgColor: green),
    onHover: .new(bgColor: red),
  );
  tearDown(BenchmarkProbe.reset);

  testWidgets('只通知状态读者，不执行无关级联；禁用清按压，不恢复旧悬停', (tester) async {
    await tester.pumpWidget(const Div(style: plain));
    final element = tester.element<DivElement>(find.byType(Div));
    final calls = <bool>[];
    element.stateSource.addListener(() => calls.add(element.pressed), states: const {.pressed});
    BenchmarkProbe.reset();
    element.setHover(true);
    element.setFocus(true, focusVisible: true);
    element.setPressed(true);
    element.setDisabledForTest(true);
    element.setHover(true);
    element.setPressed(true);
    element.setDisabledForTest(false);
    element.setFocus(false);
    expect(calls, [true, false]);
    expect(element.hovered, isFalse);
    expect(element.pressed, isFalse);
    expect(element.focusWithin, isFalse);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
  });

  testWidgets('只在选中后才可达的悬停：两种入口都先保留事实，路径命中才计算', (tester) async {
    const rule = Style(width: 24, onSelected: .new(onHover: .new(width: 48)));
    await tester.pumpWidget(const Div(style: rule));
    final host = find.byType(Div);
    final element = tester.element<DivElement>(host);
    final engine = StyleEngin(tester.element(host), rule);
    final calls = <bool>[];
    element.stateSource.addListener(() => calls.add(element.hovered), states: const {.hovered});
    BenchmarkProbe.reset();
    element.setHover(true);
    engine.setStates(hovered: true);
    expect(calls, [true]);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    engine.selected = true;
    await tester.pumpWidget(const Div(style: rule, selected: true));
    expect(BenchmarkProbe.cascadeTickCount, 2);
    expect(element.currentStyle, engine.value);
    expect(engine.value.box.width?.pxPart, 48);
    element.setHover(false);
    engine.setStates(hovered: false);
    expect(BenchmarkProbe.cascadeTickCount, 4);
    expect(calls, [true, false]);
    expect(element.currentStyle, engine.value);
    expect(engine.value.box.width?.pxPart, 24);
  });

  testWidgets('同一时间戳的两次 build 按新读取面收缩，重新读取后恢复', (tester) async {
    Widget tree(bool tap) => Div(
      child: Builder(
        builder: (context) {
          final state = Div.of(context);
          tap ? state.hasTap : state.isSelected;
          return const SizedBox.expand();
        },
      ),
    );
    await tester.pumpWidget(tree(true));
    final element = tester.element<DivElement>(find.byType(Div));
    expect(EventEngin.of(element.renderObject), isNotNull);
    await tester.pumpWidget(tree(false));
    expect(EventEngin.of(element.renderObject), isNull);
    await tester.pumpWidget(tree(true));
    expect(EventEngin.of(element.renderObject), isNotNull);
  });

  testWidgets('父级、声明、明暗与受控位一批提交；无效声明不动旧输入', (tester) async {
    await tester.pumpWidget(
      const Row(
        textDirection: .ltr,
        children: [
          Div(style: .new(color: red)),
          Div(style: plain),
        ],
      ),
    );
    final parent = tester.element<DivElement>(find.byType(Div).first);
    final element = tester.element<DivElement>(find.byType(Div).last);
    final results = <Color?>[];
    element.stateSource.addListener(() => results.add(element.currentStyle.box.bgColor), states: const {.selected});
    void update(Style next, {bool enabled = false}) {
      element.updateInputs(
        styleParent: enabled ? null : parent,
        style: next,
        event: null,
        semantics: null,
        disabled: !enabled,
        selected: !enabled,
        environmentStates: enabled ? 0 : 1 << DivState.dark.index,
        themeSwitch: null,
      );
    }

    BenchmarkProbe.reset();
    const declaration = Style(
      onSelected: .new(
        onDark: .new(onDisabled: .new(bgColor: green)),
      ),
    );
    update(declaration);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    expect(element.currentStyle.textStyle.color, red);
    expect(results, [green]);
    expect(EventEngin.of(element.renderObject), isNull);
    const invalid = Style(onTap: .new(options: .new(pixelSnap: true)));
    expect(() => update(invalid, enabled: true), throwsArgumentError);
    expect(() => element.replaceStyleForTest(invalid), throwsArgumentError);
    expect(element.parentForTest, same(parent));
    expect(element.currentStyle.box.bgColor, green);
    expect(element.disabled, isTrue);
    expect(EventEngin.of(element.renderObject), isNull);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    update(plain, enabled: true);
    expect(results, [green, null]);
    expect(BenchmarkProbe.cascadeTickCount, 2);
  });

  testWidgets('先提交再通知；监听者重入只提交最后一份声明，不递归发布', (tester) async {
    await tester.pumpWidget(const Div(style: feedback));
    final element = tester.element<DivElement>(find.byType(Div));
    final observed = <Color?>[];
    var notifying = false;
    element.stateSource.addListener(() {
      expect(notifying, isFalse);
      notifying = true;
      observed.add(element.currentStyle.box.bgColor);
      if (element.hovered) {
        element.replaceStyleForTest(const .new(bgColor: blue));
        element.replaceStyleForTest(const .new(bgColor: green));
        element.setHover(false);
      }
      notifying = false;
    }, states: const {.hovered});
    BenchmarkProbe.reset();
    element.setHover(true);
    expect(observed, [red, green]);
    expect(BenchmarkProbe.cascadeTickCount, 2);
  });

  testWidgets('焦点位同步：自身取得主焦点包含 within，焦点转给子级时仅保留 within', (tester) async {
    await tester.pumpWidget(
      const Div(
        style: .new(
          onFocusWithin: .new(bgColor: red),
          onFocus: .new(bgColor: green),
          onFocusVisible: .new(bgColor: blue),
        ),
      ),
    );
    final element = tester.element<DivElement>(find.byType(Div));
    BenchmarkProbe.reset();
    element.setFocus(true, focusVisible: true);
    element.setFocusWithin(false);
    expect(element.focusWithin, isTrue);
    expect(element.currentStyle.box.bgColor, blue);
    element.setFocus(false, focusVisible: true, focusWithin: true);
    expect(element.focusVisible, isFalse);
    expect(element.currentStyle.box.bgColor, red);
    element.setFocusWithin(false);
    expect(element.currentStyle.box.bgColor, isNull);
    expect(BenchmarkProbe.cascadeTickCount, 3);
  });

  testWidgets('撤销反馈不取消业务指针；重新接线只恢复仍可见的真实按压，闭包采用最新值', (tester) async {
    var taps = 0;
    Widget tree(Style style, int count) => Div(
      style: style,
      event: .new(onTap: (_) => taps += count),
    );
    await tester.pumpWidget(tree(feedback, 1));
    final element = tester.element<DivElement>(find.byType(Div));
    final entry = EventEngin.of(element.renderObject);
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    expect(element.pressed, isTrue);
    await tester.pumpWidget(tree(plain, 2));
    expect(EventEngin.of(element.renderObject), same(entry));
    expect(element.pressed, isFalse);
    expect(entry!.pressVisible, isTrue);
    await tester.pumpWidget(tree(feedback, 3));
    expect(element.pressed, isTrue);
    expect(element.currentStyle.box.bgColor, green);
    await gesture.up();
    expect(element.pressed, isFalse);
    expect(taps, 3);
  });

  testWidgets('按住换父保留输入，最后一个读者只撤反馈，永久卸载断开反馈后只取消一次', (tester) async {
    final key = GlobalKey();
    final calls = <String>[];
    late final EventEngin input;
    final leaf = Div(
      key: key,
      style: plain,
      event: .new(
        onTap: (_) => calls.add('tap'),
        onTapCancel: (_) => calls.add(input.onTapChanged == null ? 'cancel' : 'still bound'),
      ),
    );
    Widget tree(int branch) => Directionality(
      textDirection: .ltr,
      child: Stack(
        children: [
          for (final i in [0, 1]) SizedBox(key: ValueKey(i), width: 80, height: 20, child: i == branch ? leaf : null),
        ],
      ),
    );
    void observe() {}

    await tester.pumpWidget(tree(0));
    final node = key.currentContext! as DivElement;
    final box = node.renderObject;
    input = EventEngin.of(box)!;
    node.addInteractionListener(observe);
    final first = await tester.startGesture(const .new(20, 10), kind: .mouse);
    await tester.pumpWidget(tree(1));
    expect(key.currentContext, same(node));
    expect(EventEngin.of(box), same(input));
    expect(node.pressed, isTrue);
    expect(calls, isEmpty);

    node.removeInteractionListener(observe);
    expect(node.pressed, isFalse);
    expect(input.onTapChanged, isNull);
    expect(EventEngin.of(box), same(input));
    await first.up();
    expect(calls, ['tap']);

    node.addInteractionListener(observe);
    final second = await tester.startGesture(const .new(20, 10), kind: .mouse);
    expect(node.pressed, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(EventEngin.of(box), isNull);
    expect(input.event, isNull);
    expect(input.debugRetainedStates, isEmpty);
    expect(calls, ['tap', 'cancel']);
    await second.up();
    await tester.pump();
    expect(calls, ['tap', 'cancel']);
  });

  for (final reuse in [true, false]) {
    testWidgets('撤掉事件时取消回调重新指定${reuse ? '原' : '新'}声明，按压结束后仍接收下一次点击', (tester) async {
      final calls = <String>[];
      late DivElement node;
      late Event original;
      final replacement = Event(onTap: (_) => calls.add('new'));
      original = Event(
        onTap: (_) => calls.add('old'),
        onTapCancel: (_) {
          calls.add('cancel');
          node.setEventForTest(reuse ? original : replacement);
        },
      );
      await tester.pumpWidget(Div(style: plain, event: original));
      node = tester.element<DivElement>(find.byType(Div));
      final input = EventEngin.of(node.renderObject)!;
      final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
      node.setEventForTest(null);
      await gesture.up();
      expect(calls, ['cancel']);
      expect(EventEngin.of(node.renderObject), same(input));
      expect(input.event, same(reuse ? original : replacement));
      expect(input.pressVisible, isFalse);
      await tester.tapAt(const .new(20, 10));
      expect(calls, ['cancel', reuse ? 'old' : 'new']);
    });
  }

  testWidgets('禁用由旧事件取消，取消回调的更新胜过被打断的外层配置', (tester) async {
    final calls = <String>[];
    late DivElement element;
    void configure(Style style, Event? event, {bool disabled = false}) {
      element.updateInputs(
        styleParent: null,
        style: style,
        event: event,
        disabled: disabled,
        selected: true,
        semantics: null,
        environmentStates: 0,
        themeSwitch: null,
      );
    }

    final replacement = Event(onTap: (_) => calls.add('replacement'));
    await tester.pumpWidget(
      Div(
        style: feedback,
        event: .new(
          onTap: (_) => calls.add('stale'),
          onTapCancel: (_) {
            calls.add('cancel');
            configure(const .new(bgColor: blue), replacement);
          },
        ),
      ),
    );
    element = tester.element<DivElement>(find.byType(Div));
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    BenchmarkProbe.reset();
    configure(plain, .new(onTapCancel: (_) => calls.add('wrong')), disabled: true);
    await gesture.up();
    expect(calls, ['cancel']);
    expect(EventEngin.of(element.renderObject)?.event, same(replacement));
    expect(element.disabled, isFalse);
    expect(element.selected, isTrue);
    expect(element.currentStyle.box.bgColor, blue);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    await tester.tapAt(const .new(20, 10));
    expect(calls, ['cancel', 'replacement']);
  });
}
