import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/div_test_api.dart';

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

  test('手工声明盒挂载前多次写入只求一次，换父和离树清除旧传播边', () {
    final owners = List.generate(3, (_) => PipelineOwner());
    final first = RenderDiv(style: const .new(color: red));
    final second = RenderDiv(style: const .new(color: blue));
    owners[0].rootNode = first;
    owners[1].rootNode = second;
    BenchmarkProbe.reset();
    final child = RenderDiv()
      ..style = plain
      ..style = const .new(width: 120)
      ..setDark(true)
      ..setStyleParent(first);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    for (var i = 0; i < 20; i++) {
      BenchmarkProbe.reset();
      owners[2].rootNode = child;
      expect(BenchmarkProbe.cascadeTickCount, 1);
      expect(child.committedResolvedStyle.textStyle.color, red);
      expect(first.resourcesForTest.logicalChildren, 1);
      child.setStyleParent(second);
      expect(first.resourcesForTest.logicalChildren, 0);
      expect(second.resourcesForTest.logicalChildren, 1);
      expect(child.committedResolvedStyle.textStyle.color, blue);
      first.style = const .new(color: green);
      expect(child.committedResolvedStyle.textStyle.color, blue);
      expect(BenchmarkProbe.cascadeTickCount, 3);
      owners[2].rootNode = null;
      expect(second.resourcesForTest.logicalChildren, 0);
      second.style = const .new(color: green);
      second.style = const .new(color: blue);
      first.style = const .new(color: red);
      expect(BenchmarkProbe.cascadeTickCount, 6);
      child.setStyleParent(first);
    }
    for (final owner in owners) {
      owner.rootNode = null;
      owner.dispose();
    }
    child.dispose();
    first.dispose();
    second.dispose();
  });

  test('逻辑父先销毁：仍挂载与稍后重挂的两条边都回到各自的物理父', () {
    final owners = List.generate(3, (_) => PipelineOwner());
    final portal = RenderDiv(style: const .new(color: red));
    owners.first.rootNode = portal;
    final live = RenderDiv()..setStyleParent(portal);
    final parked = RenderDiv()..setStyleParent(portal);
    final a = RenderDiv.resolved(const .new(textStyle: .new(color: blue)))..add(live);
    final b = RenderDiv.resolved(const .new(textStyle: .new(color: green)))..add(parked);
    owners[1].rootNode = a;
    owners[2].rootNode = b;
    expect(portal.resourcesForTest.logicalChildren, 2);
    expect(live.committedResolvedStyle.currentColor, red);
    expect(parked.committedResolvedStyle.currentColor, red);
    owners[2].rootNode = null;
    expect(portal.resourcesForTest.logicalChildren, 1);
    owners.first.rootNode = null;
    portal.dispose();
    owners[2].rootNode = b;
    expect(live.committedResolvedStyle.currentColor, blue);
    expect(parked.committedResolvedStyle.currentColor, green);
    expect(() => parked.setStyleParent(portal), throwsStateError);
    a.applyStyle(const .new(textStyle: .new(color: green)));
    expect(live.committedResolvedStyle.currentColor, green);
    for (final owner in owners) {
      owner.rootNode = null;
      owner.dispose();
    }
    a.remove(live);
    b.remove(parked);
    for (final box in [a, b, live, parked]) {
      box.dispose();
    }
  });

  test('传播中的回调给另一条逻辑边换父，旧遍历快照不能覆盖新值', () {
    final owners = List.generate(4, (_) => PipelineOwner());
    final first = RenderDiv(style: const .new(color: red));
    final next = RenderDiv(style: const .new(color: green));
    final a = RenderDiv()..setStyleParent(first);
    final b = RenderDiv()..setStyleParent(first);
    final nodes = [first, next, a, b];
    for (var i = 0; i < nodes.length; i++) {
      owners[i].rootNode = nodes[i];
    }
    a.ensureCascadeBridgeChanges().addListener(() => b.setStyleParent(next));
    first.style = const .new(color: blue);
    expect(first.resourcesForTest.logicalChildren, 1);
    expect(next.resourcesForTest.logicalChildren, 1);
    expect(a.committedResolvedStyle.currentColor, blue);
    expect(b.committedResolvedStyle.currentColor, green);
    for (final i in [3, 2, 1, 0]) {
      owners[i].rootNode = null;
      owners[i].dispose();
      nodes[i].dispose();
    }
  });

  test('预装的手工声明树也先接父快照，跨普通盒首挂和重挂每节点一次', () {
    final owner = PipelineOwner();
    final leaf = RenderDiv();
    final mid = RenderDiv()..add(leaf);
    final bridge = RenderProxyBox(mid);
    final top = RenderDiv()..add(bridge);
    for (final color in [red, blue]) {
      top.style = .new(color: color, vars: {#ink: color});
      BenchmarkProbe.reset();
      owner.rootNode = top;
      expect(leaf.committedResolvedStyle.currentColor, color);
      expect(leaf.committedResolvedStyle.inheritedVars.map[#ink], color);
      expect(BenchmarkProbe.cascadeTickCount, 3);
      owner.rootNode = null;
    }
    top.remove(bridge);
    bridge.child = null;
    mid.remove(leaf);
    for (final box in [top, bridge, mid, leaf]) {
      box.dispose();
    }
    owner.dispose();
  });

  test('子级首挂的提交回调再次修改父级，不能被待挂载保护挡掉', () {
    final owner = PipelineOwner();
    final child = RenderDiv();
    final top = RenderDiv(style: const .new(color: red))..add(child);
    final changes = child.ensureCascadeBridgeChanges();
    void replace() {
      changes.removeListener(replace);
      top.style = const .new(color: green);
    }

    changes.addListener(replace);
    owner.rootNode = top;
    expect(child.committedResolvedStyle.currentColor, green);
    owner.rootNode = null;
    top.remove(child);
    top.dispose();
    child.dispose();
    owner.dispose();
  });

  testWidgets('只通知状态读者，不执行无关级联；禁用清按压，不恢复旧悬停', (tester) async {
    await tester.pumpWidget(const Div(style: plain));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final calls = <bool>[];
    box.stateSource.addListener(() => calls.add(box.internalStateHas(.pressed)), states: const {.pressed});
    BenchmarkProbe.reset();
    box.setHover(true);
    box.setFocus(true, focusVisible: true);
    box.setTap(true);
    box.disabled = true;
    box.setHover(true);
    box.setTap(true);
    box.disabled = false;
    box.setFocus(false);
    expect(calls, [true, false]);
    expect(box.internalStateHas(.hovered), isFalse);
    expect(box.internalStateHas(.pressed), isFalse);
    expect(box.internalStateHas(.focusWithin), isFalse);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
  });

  testWidgets('只在选中后才可达的悬停：两种入口都先保留事实，路径命中才计算', (tester) async {
    const rule = Style(width: 24, onSelected: .new(onHover: .new(width: 48)));
    await tester.pumpWidget(const Div(style: rule));
    final host = find.byType(Div);
    final box = tester.renderObject<RenderDiv>(host);
    final engine = StyleEngin(tester.element(host), rule);
    final calls = <bool>[];
    box.stateSource.addListener(() => calls.add(box.internalStateHas(.hovered)), states: const {.hovered});
    BenchmarkProbe.reset();
    box.setHover(true);
    engine.setStates(hovered: true);
    expect(calls, [true]);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    engine.selected = true;
    await tester.pumpWidget(const Div(style: rule, selected: true));
    expect(BenchmarkProbe.cascadeTickCount, 2);
    expect(box.committedResolvedStyle, engine.value);
    expect(engine.value.box.width?.pxPart, 48);
    box.setHover(false);
    engine.setStates(hovered: false);
    expect(BenchmarkProbe.cascadeTickCount, 4);
    expect(calls, [true, false]);
    expect(box.committedResolvedStyle, engine.value);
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
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    expect(box.eventInput, isNotNull);
    await tester.pumpWidget(tree(false));
    expect(box.eventInput, isNull);
    await tester.pumpWidget(tree(true));
    expect(box.eventInput, isNotNull);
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
    final parent = tester.renderObject<RenderDiv>(find.byType(Div).first);
    final box = tester.renderObject<RenderDiv>(find.byType(Div).last);
    final results = <Color?>[];
    box.stateSource.addListener(() => results.add(box.committedResolvedStyle.box.bgColor), states: const {.selected});
    void update(Style next, {bool enabled = false}) {
      box.updateWidgetConfiguration(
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
    expect(box.committedResolvedStyle.textStyle.color, red);
    expect(results, [green]);
    expect(box.eventInput, isNull);
    const invalid = Style(onTap: .new(options: .new(pixelSnap: true)));
    expect(() => update(invalid, enabled: true), throwsArgumentError);
    expect(() => box.style = invalid, throwsArgumentError);
    expect(box.internalStyleParent, same(parent));
    expect(box.style, same(declaration));
    expect(box.disabled, isTrue);
    expect(box.eventInput, isNull);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    update(plain, enabled: true);
    expect(results, [green, null]);
    expect(BenchmarkProbe.cascadeTickCount, 2);
  });

  testWidgets('先提交再通知；监听者重入只提交最后一份声明，不递归发布', (tester) async {
    await tester.pumpWidget(const Div(style: feedback));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final observed = <Color?>[];
    var notifying = false;
    box.stateSource.addListener(() {
      expect(notifying, isFalse);
      notifying = true;
      observed.add(box.committedResolvedStyle.box.bgColor);
      if (box.internalStateHas(.hovered)) {
        box.style = const .new(bgColor: blue);
        box.style = const .new(bgColor: green);
        box.setHover(false);
      }
      notifying = false;
    }, states: const {.hovered});
    BenchmarkProbe.reset();
    box.setHover(true);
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
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    BenchmarkProbe.reset();
    box.setFocus(true, focusVisible: true);
    box.setFocusWithin(false);
    expect(box.internalStateHas(.focusWithin), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, blue);
    box.setFocus(false, focusVisible: true, focusWithin: true);
    expect(box.internalStateHas(.focusVisible), isFalse);
    expect(box.committedResolvedStyle.box.bgColor, red);
    box.setFocusWithin(false);
    expect(box.committedResolvedStyle.box.bgColor, isNull);
    expect(BenchmarkProbe.cascadeTickCount, 3);
  });

  testWidgets('撤销反馈不取消业务指针；重新接线只恢复仍可见的真实按压，闭包采用最新值', (tester) async {
    var taps = 0;
    Widget tree(Style style, int count) => Div(
      style: style,
      event: .new(onTap: (_) => taps += count),
    );
    await tester.pumpWidget(tree(feedback, 1));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final entry = box.eventInput;
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    expect(box.internalStateHas(.pressed), isTrue);
    await tester.pumpWidget(tree(plain, 2));
    expect(box.eventInput, same(entry));
    expect(box.internalStateHas(.pressed), isFalse);
    expect(entry!.pressVisible, isTrue);
    await tester.pumpWidget(tree(feedback, 3));
    expect(box.internalStateHas(.pressed), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, green);
    await gesture.up();
    expect(box.internalStateHas(.pressed), isFalse);
    expect(taps, 3);
  });

  testWidgets('禁用由旧事件取消，取消回调的更新胜过被打断的外层配置', (tester) async {
    final calls = <String>[];
    late RenderDiv box;
    void configure(Style style, Event? event, {bool disabled = false}) {
      box.updateWidgetConfiguration(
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
    box = tester.renderObject<RenderDiv>(find.byType(Div));
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    BenchmarkProbe.reset();
    configure(plain, .new(onTapCancel: (_) => calls.add('wrong')), disabled: true);
    await gesture.up();
    expect(calls, ['cancel']);
    expect(box.event, same(replacement));
    expect(box.disabled, isFalse);
    expect(box.internalStateHas(.selected), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, blue);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    await tester.tapAt(const .new(20, 10));
    expect(calls, ['cancel', 'replacement']);
  });
}
