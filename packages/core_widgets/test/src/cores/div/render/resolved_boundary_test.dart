import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/div_test_api.dart';

void main() {
  const red = Color(0xffff0000);
  const blue = Color(0xff0000ff);
  const green = Color(0xff00ff00);
  tearDown(BenchmarkProbe.reset);

  testWidgets('实例直接驱动手工盒：只求一次目标，没有 Div、事件、动画和隐式重算', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    BenchmarkProbe.reset();
    final engine = StyleEngin(
      context,
      const .new(
        width: 50,
        height: 10,
        onSelected: .new(width: '50%'),
        onDisabled: .new(bgColor: red),
      ),
    );
    final box = RenderDiv.resolved(engine.value);
    final root = RenderProxyBox(box);
    engine.onChanged = box.applyStyle;
    const limits = BoxConstraints(maxWidth: 180, maxHeight: 80);
    root.layout(limits);
    expect(box.size, const Size(50, 10));
    engine.setStates(selected: true, disabled: true);
    expect(box.committedResolvedStyle, same(engine.value));
    expect(engine.value.box.width?.percentPart, 50);
    root.layout(limits);
    expect(box.size, const Size(90, 10));
    root.layout(const BoxConstraints(maxWidth: 220, maxHeight: 80));
    expect(box.size, const Size(110, 10));
    expect(BenchmarkProbe.cascadeTickCount, 2);
    expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
    expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
    engine.onChanged = null;
    root.child = null;
    box.dispose();
    root.dispose();
    engine.selected = false;
    expect(engine.value.box.width?.pxPart, 50);
  });

  test('销毁后允许晚到的退订，不允许借解绑重建监听源', () {
    BenchmarkProbe.reset();
    final box = RenderDiv();
    final observer = DivRenderObserver.from(box)!;
    void listener() {}
    observer.removeInteractionListener(listener);
    expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
    observer.addInteractionListener(listener);
    observer.styleChanges.addListener(listener);
    box.dispose();
    observer.removeInteractionListener(listener);
    box.removeCascadeBridgeListener(listener);
    expect(BenchmarkProbe.stateSourceInstantiateCount, 1);
    expect(() => observer.styleChanges, throwsStateError);
    expect(() => observer.addInteractionListener(listener), throwsStateError);
  });

  testWidgets('正例启用探针；手工盒子构造、更新和重挂不解析、不绑定输入和时钟', (tester) async {
    BenchmarkProbe.reset();
    await tester.pumpWidget(
      Div(
        style: const .new(
          width: 16,
          height: 8,
          onTap: .new(width: 20),
          onFocus: .new(width: 32),
          transition: [.field(.width)],
        ),
      ),
    );
    final declared = tester.renderObject<RenderDiv>(find.byType(Div));
    declared.stateSource;
    declared.setTap(true);
    expect(BenchmarkProbe.cascadeTickCount, greaterThan(0));
    expect(BenchmarkProbe.eventDispatcherInstantiateCount, greaterThan(0));
    expect(BenchmarkProbe.animDriverInstantiateCount, greaterThan(0));
    expect(BenchmarkProbe.stateSourceInstantiateCount, greaterThan(0));
    expect(BenchmarkProbe.focusStateInstantiateCount, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    BenchmarkProbe.reset();

    final owner = PipelineOwner();
    final box = RenderDiv.resolved(.initial);
    var commits = 0;
    BenchmarkProbe.onCascade = (node, stage, _) {
      expect(node, same(box));
      expect(stage, 'commit');
      commits++;
    };
    for (var i = 0; i < 20; i++) {
      final root = RenderProxyBox(box);
      box.applyStyle(
        .new(
          box: .new(width: .pixels(20 + i.toDouble()), height: const .pixels(8)),
        ),
      );
      owner.rootNode = root;
      root.layout(const BoxConstraints(maxWidth: 80, maxHeight: 80));
      expect(box.size, Size(20 + i.toDouble(), 8));
      box.applyStyle(.initial);
      box.applyStyle(.initial);
      expect(box.ownerNode, isNull);
      expect(box.eventInput, isNull);
      expect(box.hasActiveAnimationsForTest, isFalse);
      expect(box.targetStyleForTest, same(box.committedResolvedStyle));
      expect(() => box.setStyleParent(null), throwsStateError);
      expect(() => box.refreshTickerMode(), throwsStateError);
      expect(() => box.stateSource, throwsStateError);
      owner.rootNode = null;
      root.child = null;
      root.dispose();
    }
    expect(commits, 40);
    box.dispose();
    owner.dispose();
    expect(BenchmarkProbe.performLayoutCount, 20);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    expect(BenchmarkProbe.builderBuildCount, 0);
    expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
    expect(BenchmarkProbe.focusStateInstantiateCount, 0);
    expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
    expect(BenchmarkProbe.varSources, 0);
  });

  test('固定盒隔断上游字段、变量和选区，允许预装的声明子树继承当前帧', () {
    final owner = PipelineOwner();
    final parent = RenderDiv(
      style: const .new(
        color: red,
        vars: {#x: 1},
        onSelection: .new(color: red),
      ),
    );
    final boundary = RenderDiv.resolved(
      const .new(
        textStyle: .new(color: blue),
        inheritedVars: .new({#x: 2}),
      ),
    );
    final child = RenderDiv(
      style: const .new(onHover: .new(vars: {#x: 4})),
    );
    final proxy = RenderProxyBox(child);
    boundary.add(proxy);
    parent.add(boundary);
    owner.rootNode = parent;
    final first = boundary.committedResolvedStyle;
    expect(child.committedResolvedStyle.textStyle.color, blue);
    expect(child.committedResolvedStyle.inheritedVars.map[#x], 2);
    expect(child.resolveSelectionPaint().color, isNull);
    final paths = <(Object, String)>[];
    BenchmarkProbe.onCascade = (node, stage, _) => paths.add((node, stage));
    parent.style = const .new(color: green, vars: {#x: 3});
    expect(boundary.committedResolvedStyle, same(first));
    expect(child.committedResolvedStyle.textStyle.color, blue);
    expect(child.committedResolvedStyle.inheritedVars.map[#x], 2);
    expect(paths.every((entry) => identical(entry.$1, parent)), isTrue);
    paths.clear();
    boundary.applyStyle(
      .new(
        textStyle: const .new(color: red),
        inheritedVars: const .new({#x: 5}),
        local: ResolvedStyle.localValues(selectionColor: green),
      ),
    );
    expect(child.committedResolvedStyle.textStyle.color, red);
    expect(child.committedResolvedStyle.inheritedVars.map[#x], 5);
    expect(child.resolveSelectionPaint().color, green);
    expect(paths, [(boundary, 'commit'), (child, 'resolve'), (child, 'commit')]);
    owner.rootNode = null;
    parent.remove(boundary);
    boundary.remove(proxy);
    proxy.child = null;
    proxy.dispose();
    child.dispose();
    boundary.dispose();
    parent.dispose();
    owner.dispose();
  });
}
