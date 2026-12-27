import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:core_widgets/src/cores/style/bit_mask.dart';
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/div_test_api.dart';

void main() {
  const red = Color(0xffff0000);
  const green = Color(0xff00ff00);
  const blue = Color(0xff0000ff);
  const frame = Duration(milliseconds: 16);
  tearDown(BenchmarkProbe.reset);

  testWidgets('共享初始快照已经提交：空 → 定尺寸 → 空 → 定尺寸都能重新布局', (tester) async {
    Widget tree(Style style) => Center(child: Div(style: style));
    await tester.pumpWidget(tree(.new()));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    expect(box.committedResolvedStyle, same(ResolvedStyle.initial));
    final initialLayouts = box.debugLayoutCount;
    for (final width in [48.0, 72.0]) {
      await tester.pumpWidget(tree(.new(width: width, height: 8, bgColor: green)));
      expect(tester.renderObject<RenderDiv>(find.byType(Div)), same(box));
      expect(box.size, Size(width, 8));
      expect(box.committedResolvedStyle.box.bgColor, green);
      await tester.pumpWidget(tree(.new()));
      expect(box.size, Size.zero);
      expect(box.committedResolvedStyle, same(ResolvedStyle.initial));
    }
    expect(box.debugLayoutCount, initialLayouts + 4);
  });

  testWidgets('撤销本层颜色后使用最新父快照；被遮挡期间不求值、不布局', (tester) async {
    Widget tree(Color parent, Color? local) => Directionality(
      textDirection: .ltr,
      child: Div(
        style: .new(color: parent),
        child: Div(
          style: .new(color: local),
          child: 'Ag',
        ),
      ),
    );
    await tester.pumpWidget(tree(red, green));
    final child = tester.renderObject<RenderDiv>(find.byType(Div).last);
    final layouts = child.debugLayoutCount;
    final calls = <Object>[];
    BenchmarkProbe.onCascade = (node, stage, _) {
      if (stage == 'resolve') calls.add(node);
    };
    await tester.pumpWidget(tree(blue, green));
    expect(calls, [tester.renderObject<RenderDiv>(find.byType(Div).first)]);
    expect(child.debugLayoutCount, layouts);
    expect(child.committedResolvedStyle.textStyle.color, green);
    await tester.pumpWidget(tree(blue, null));
    expect(tester.renderObject<RenderDiv>(find.byType(Div).last), same(child));
    expect(child.committedResolvedStyle.textStyle.color, blue);
  });

  testWidgets('撤销本层遮挡只传播恢复的字段，孙级仍保留自己的覆盖', (tester) async {
    Widget tree(Color color, bool cover) => Directionality(
      textDirection: .ltr,
      child: Div(
        style: .new(color: color, fontSize: 18),
        child: Div(
          style: cover ? const .new(color: green) : null,
          child: const Div(style: .new(fontSize: 12), child: 'Ag'),
        ),
      ),
    );
    await tester.pumpWidget(tree(red, true));
    final leaf = tester.renderObject<RenderDiv>(find.byType(Div).last);
    final layouts = leaf.debugLayoutCount;
    await tester.pumpWidget(tree(blue, true));
    expect(leaf.debugLayoutCount, layouts);
    expect(leaf.committedResolvedStyle.textStyle.color, green);
    await tester.pumpWidget(tree(blue, false));
    expect(leaf.committedResolvedStyle.textStyle.color, blue);
    expect(leaf.committedResolvedStyle.textStyle.fontSize, 12);
  });

  testWidgets('同一个读者 hasTap → isSelected → hasTap：按压反馈恢复且只通知一次', (tester) async {
    final tap = ValueNotifier(true);
    addTearDown(tap.dispose);
    final changes = <bool>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          child: ValueListenableBuilder<bool>(
            valueListenable: tap,
            builder: (context, track, _) {
              final source = Div.of(context);
              if (track) {
                changes.add(source.hasTap);
              } else {
                source.isSelected;
              }
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    for (final track in [true, false, true]) {
      tap.value = track;
      await tester.pump(frame);
      expect(box.stateSource.hasListenerFor(.pressed), track);
      expect(box.eventInput != null, track);
      changes.clear();
      final mouse = await tester.startGesture(const .new(30, 30), kind: .mouse);
      await tester.pump(frame);
      await mouse.up();
      await tester.pump(frame);
      expect(changes, track ? [true, false] : isEmpty);
    }
  });

  testWidgets('同次重建先读 selected 再读 hasTap 不取消按压；读者与命令式监听取并集', (tester) async {
    final reads = ValueNotifier(0);
    addTearDown(reads.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          child: ValueListenableBuilder<int>(
            valueListenable: reads,
            builder: (context, mode, _) {
              final state = Div.of(context);
              if (mode != 0) state.isSelected;
              if (mode != 2) state.hasTap;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final input = box.eventInput!;
    final mouse = await tester.startGesture(const .new(30, 30), kind: .mouse);
    reads.value = 1;
    await tester.pump(frame);
    expect(box.eventInput, same(input));
    expect(input.pressVisible, isTrue);
    void listen() {}
    box.stateSource.addListener(listen, states: {.pressed});
    reads.value = 2;
    await tester.pump(frame);
    expect(box.eventInput, same(input));
    box.stateSource.removeListener(listen);
    expect(box.eventInput, isNull);
    expect(box.internalStateHas(.pressed), isFalse);
    await mouse.up();
    box.stateSource.addListener(listen, states: {.pressed});
    expect(box.eventInput, isNotNull);
    box.stateSource.removeListener(listen);
    expect(box.eventInput, isNull);
  });

  testWidgets('多个读者先后离树只撤反馈，不取消进行中的业务点击', (tester) async {
    final count = ValueNotifier(2);
    addTearDown(count.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          event: .new(onTap: (_) => taps++),
          child: ValueListenableBuilder<int>(
            valueListenable: count,
            builder: (context, n, _) => Stack(
              children: [
                const SizedBox.expand(),
                for (var i = 0; i < n; i++)
                  Builder(
                    builder: (context) {
                      Div.of(context).hasTap;
                      return const SizedBox();
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final input = box.eventInput!;
    final mouse = await tester.startGesture(const .new(30, 30), kind: .mouse);
    count.value = 1;
    await tester.pump(frame);
    expect(input.onTapChanged, isNotNull);
    expect(box.internalStateHas(.pressed), isTrue);
    count.value = 0;
    await tester.pump(frame);
    expect(box.eventInput, same(input));
    expect(input.onTapChanged, isNull);
    expect(box.internalStateHas(.pressed), isFalse);
    await mouse.up();
    await tester.pump(frame);
    expect(taps, 1);
  });

  testWidgets('回调重入另一个根和本根的同字段提交都生效，外层不会写回旧父值', (tester) async {
    const branch = Div(
      style: .new(color: red),
      child: Div(child: Div(child: 'Ag')),
    );
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Column(children: [branch, branch]),
      ),
    );
    RenderDiv box(int i) => tester.renderObject<RenderDiv>(find.byType(Div).at(i));
    final first = box(0), other = box(3);
    final changes = box(1).ensureCascadeBridgeChanges();
    void replace() {
      changes.removeListener(replace);
      other.style = const .new(color: blue);
      first.style = const .new(color: green);
    }

    changes.addListener(replace);
    first.style = const .new(color: blue);
    await tester.pump(frame);
    for (var i = 0; i < 6; i++) {
      expect(box(i).committedResolvedStyle.textStyle.color, i < 3 ? green : blue);
    }
  });

  testWidgets('纯变量只局部合并；遮挡颜色和变量时截断，退出变体后使用新父表', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Div(
          style: .new(color: red, vars: {#x: 1}),
          child: Div(
            style: .new(
              onHover: .new(color: green, vars: {#x: 3}),
            ),
            child: Div(child: 'Ag'),
          ),
        ),
      ),
    );
    final root = tester.renderObject<RenderDiv>(find.byType(Div).first);
    final middle = tester.renderObject<RenderDiv>(find.byType(Div).at(1));
    final leaf = tester.renderObject<RenderDiv>(find.byType(Div).last);
    final calls = <Object>[];
    BenchmarkProbe.onCascade = (node, stage, _) {
      if (stage == 'resolve') calls.add(node);
    };
    root.style = const .new(color: red, vars: {#x: 4});
    expect(calls, [root, middle]);
    expect(leaf.committedResolvedStyle.inheritedVars.map[#x], 4);
    middle.setHover(true);
    calls.clear();
    root.style = const .new(color: blue, vars: {#x: 2});
    expect(calls, [root, middle]);
    expect(leaf.committedResolvedStyle.inheritedVars.map[#x], 3);
    expect(leaf.committedResolvedStyle.textStyle.color, green);
    middle.setHover(false);
    expect(leaf.committedResolvedStyle.inheritedVars.map[#x], 2);
    expect(leaf.committedResolvedStyle.textStyle.color, blue);
  });

  testWidgets('父同批更新颜色和变量：每个直接子级求值一次，变量按键派发且主题过渡不重播', (tester) async {
    final x = <int?>[];
    var unrelated = 0;
    final path = <(String, bool)>[];
    final tree = Div(
      style: const .new(
        color: red,
        vars: {#x: 1},
        onDark: .new(color: blue, vars: {#x: 2}),
      ),
      child: Div(
        style: const .new(
          onHover: .new(vars: {#x: 3}),
          transition: [.field(.color)],
        ),
        child: Column(
          children: [
            Builder(
              builder: (context) {
                x.add(Div.of(context).getVar<int>(#x));
                return const SizedBox();
              },
            ),
            Builder(
              builder: (context) {
                unrelated++;
                Div.of(context).getVar<int>(#y);
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    Widget theme(Brightness mode) => Directionality(
      textDirection: .ltr,
      child: ThemeModeProvider(
        data: .new(brightness: mode),
        child: tree,
      ),
    );
    await tester.pumpWidget(theme(.light));
    final child = tester.renderObject<RenderDiv>(find.byType(Div).last);
    BenchmarkProbe.onCascade = (node, stage, mask) {
      if (identical(node, child)) path.add((stage, FieldMask.has(mask as FieldMask, TransitionField.color.index)));
    };
    await tester.pumpWidget(theme(.dark));
    await tester.pump(frame);
    expect(path, [('resolve', true), ('commit', true), ('vars', true)]);
    expect(child.committedResolvedStyle.textStyle.color, blue);
    expect(child.hasActiveAnimationsForTest, isFalse);
    child.setHover(true);
    await tester.pump(frame);
    child.setHover(false);
    await tester.pump(frame);
    expect(x, [1, 2, 3, 2]);
    expect(unrelated, 1);
  });
}
