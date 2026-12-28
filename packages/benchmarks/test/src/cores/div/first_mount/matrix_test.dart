import 'dart:convert';
import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, DivElement, EventEngin, RenderDiv;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart';
import 'cases.dart';
import 'manual.dart' show SnapshotHost;

void main() {
  final env = Platform.environment;
  final mode = env['MOUNT_MODE'] ?? 'shared';
  const n = 100;
  // 默认核对全部静态场景。列表单独检查滚动和按压；计时场景由独立入口选择。
  final group = env['MOUNT_MATRIX'] ?? MountCase.values.where((scene) => scene != .list).map((e) => e.name).join(',');
  // 只在结构核对时遍历，绝不进入 Profile 的计时帧。
  void count(WidgetTester tester, Widget root, String scenario, String arm, {String phase = 'mount'}) {
    if (env['MOUNT_COUNTS'] != '1') return;
    var elements = 0;
    var renders = 0;
    void visit(Element node) {
      elements++;
      if (node is RenderObjectElement) renders++;
      node.visitChildren(visit);
    }

    visit(tester.element(find.byWidget(root)));
    final data = {
      'case': scenario,
      'arm': arm,
      'phase': phase,
      'mode': scenario == 'list' ? 'vary' : mode,
      'elements': elements,
      'renderObjects': renders,
      'resolves': BenchmarkProbe.cascadeTickCount,
      'builders': BenchmarkProbe.builderBuildCount,
      'layouts': BenchmarkProbe.performLayoutCount,
      'text': BenchmarkProbe.textLayerInstantiateCount,
      'textInputs': BenchmarkProbe.textInputCount,
      'paint': BenchmarkProbe.paintControllerInstantiateCount,
      'classify': BenchmarkProbe.paintClassifyCount,
      'events': BenchmarkProbe.eventDispatcherInstantiateCount,
    };
    stdout.writeln('MOUNT_COUNTS ${jsonEncode(data)}');
  }

  testWidgets('挂载矩阵 $group / $mode：新节点、外框和按需分配', (tester) async {
    final body = ValueNotifier<Widget>(EmptyWidget.instance);
    addTearDown(body.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(1066, 864);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: DefaultTextStyle(
          style: MountCase.textStyle,
          child: Align(
            alignment: .topLeft,
            child: ValueListenableBuilder<Widget>(valueListenable: body, builder: (_, child, _) => child),
          ),
        ),
      ),
    );

    for (final name in group.split(',')) {
      final scene = MountCase.values.byName(name);
      final text = const {
        MountCase.text,
        MountCase.styled,
        MountCase.han,
        MountCase.mixed,
        MountCase.rich,
        MountCase.label,
      }.contains(scene);
      List<Rect>? official;
      for (final arm in ['flutter', 'div']) {
        final useDiv = arm == 'div';
        final tree = scene.batch(arm, mode, n) as Wrap;
        expect(find.byWidget(EmptyWidget.instance), findsOneWidget);
        BenchmarkProbe.reset();
        body.value = tree;
        await tester.pump();
        count(tester, tree, name, arm);
        final elements = <Element>[];
        tester.element(find.byWidget(tree)).visitChildElements(elements.add);
        expect(elements, hasLength(n));
        final rects = [
          for (final element in elements)
            (element.findRenderObject()! as RenderBox).localToGlobal(.zero) & element.size!,
        ];
        if (useDiv) {
          expect(rects, official, reason: name);
          // 只在结构测试中核对对象图，避免检查或快照读数进入计时区间。
          final nodes = tester.elementList<DivElement>(find.byType(Div));
          final boxes = <RenderDiv>{};
          for (final node in nodes) {
            final box = node.renderObject;
            expect(boxes.add(box), isTrue);
            if (scene == .empty || scene == .emptyStyle) {
              expect(box.committedResolvedStyle, same(ResolvedStyle.initial));
            }
            expect(DivElement.from(box), same(node));
            expect(node.targetStyle, same(box.committedResolvedStyle));
            expect(TextWork.primaryLayouts(box), text ? 1 : null, reason: '主排版器只在布局时调用一次 layout');
            expect(EventEngin.of(box), isNull);
            expect(node.focusNode, isNull);
            final resources = node.resourcesForTest;
            expect(resources.timeline || resources.ticker || resources.input || resources.state, isFalse);
          }
          expect(boxes, hasLength(n));
          expect(BenchmarkProbe.performLayoutCount, n);
          if (scene == .size || scene == .color) {
            expect(
              (Set<Object>.identity()..addAll(nodes.map((node) => node.widget.style!))).length,
              mode == 'shared' ? 1 : n,
            );
          }
        } else {
          official = rects;
          expect(BenchmarkProbe.performLayoutCount, 0);
        }
        expect(BenchmarkProbe.cascadeTickCount, useDiv ? n : 0);
        // 这批静态声明只需目标。即使逐行新建，也不该为以后可能发生的覆盖分配稀疏表。
        expect(BenchmarkProbe.declarationListCount, 0, reason: '$name · $mode · $arm');
        final builds = BenchmarkProbe.builderBuildCount;
        if (!useDiv || scene == .empty || scene == .emptyStyle) {
          expect(builds, 0);
        } else if (!text) {
          // 矩阵中的非文字盒只有尺寸和底色，逐行新建声明也无需可变中间结果。
          expect(builds, 0, reason: name);
          expect(BenchmarkProbe.boxBufferCount, 0, reason: name);
        } else if (mode == 'shared') {
          expect(builds, lessThanOrEqualTo(1), reason: name);
        } else {
          expect(builds, n, reason: name);
        }
        expect(BenchmarkProbe.textLayerInstantiateCount, useDiv && text ? n : 0);
        expect(BenchmarkProbe.textPainterConfigureCount, useDiv && text ? n : 0);
        expect(BenchmarkProbe.textPainterInvalidationCount, 0, reason: '$name · $mode · $arm 首挂不作废空排版器');
        expect(BenchmarkProbe.textInputCount, useDiv && text ? n : 0, reason: '静态首绘不重复组装文字输入');
        expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
        expect(BenchmarkProbe.paintControllerInstantiateCount, 0, reason: name);
        expect(BenchmarkProbe.paintClassifyCount, 0, reason: name);
        expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
        expect(BenchmarkProbe.focusStateInstantiateCount, 0);
        expect(BenchmarkProbe.varSources, 0);
        expect(BenchmarkProbe.animDriverInstantiateCount, 0);
        body.value = EmptyWidget.instance;
        await tester.pump();
        expect(elements.where((e) => e.mounted), isEmpty);
      }
    }
  }, semanticsEnabled: false);

  testWidgets('100 个普通 Widget 子树只增加继承作用域，不创建交互、时间线或文本层', (tester) async {
    final tree = Wrap(children: .filled(n, const Div(child: SizedBox(width: 42, height: 8))));
    await tester.pumpWidget(EmptyWidget.instance);
    BenchmarkProbe.reset();
    await tester.pumpWidget(Directionality(textDirection: .ltr, child: tree));
    final descendants = tester.elementList(
      find.descendant(of: find.byWidget(tree), matching: find.byElementPredicate((_) => true)),
    );
    // 不计共同的 Wrap。每行至多 Div、继承作用域、SizedBox；中间不包代理盒。
    expect(descendants.length, lessThanOrEqualTo(3 * n));
    expect(descendants.whereType<RenderObjectElement>(), hasLength(2 * n));
    final nodes = descendants.whereType<DivElement>();
    expect(nodes, hasLength(n));
    for (final node in nodes) {
      final resources = node.resourcesForTest;
      expect(resources.input || resources.state || resources.timeline, isFalse);
      expect(node.focusNode, isNull);
      expect(node.currentStyle, same(node.targetStyle));
      expect(node.renderObject.childCount, 1);
    }
    expect(BenchmarkProbe.cascadeTickCount, n);
    expect(BenchmarkProbe.performLayoutCount, n);
    expect(BenchmarkProbe.textLayerInstantiateCount, 0);
    expect(BenchmarkProbe.varSources, 0);
    expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
  }, semanticsEnabled: false);

  testWidgets('手工宿主 100 个真实新盒与 100 次布局，未触发目标计算、输入或时钟', (tester) async {
    for (final scene in [MountCase.size, MountCase.color]) {
      await tester.pumpWidget(EmptyWidget.instance);
      BenchmarkProbe.reset();
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Align(child: SnapshotHost.batch(scene, n)),
        ),
      );
      final boxes = tester
          .renderObjectList<RenderProxyBox>(find.byType(SnapshotHost))
          .map((proxy) => proxy.child! as RenderDiv)
          .toSet();
      expect(boxes, hasLength(n));
      for (final box in boxes) {
        expect(DivElement.from(box), isNull);
        expect(box.size, const Size(48, 8));
        expect(box.committedResolvedStyle.box.bgColor, scene == .color ? MountCase.ink : null);
      }
      expect(BenchmarkProbe.performLayoutCount, n);
      expect(BenchmarkProbe.cascadeTickCount, 0);
      expect(BenchmarkProbe.eventDispatcherInstantiateCount, 0);
      expect(BenchmarkProbe.animDriverInstantiateCount, 0);
      expect(BenchmarkProbe.stateSourceInstantiateCount, 0);
      await tester.pumpWidget(EmptyWidget.instance);
      expect(boxes.every((box) => box.parent == null && !box.attached && box.debugDisposed == true), isTrue);
    }
  });

  testWidgets('列表首屏和滚入各 10 个新行，按压与释放的背景一致', (tester) async {
    for (final arm in ['flutter', 'div']) {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final batch = MountCase.list.batch(arm, 'vary', n, scroll: scroll);
      BenchmarkProbe.reset();
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: DefaultTextStyle(
            style: MountCase.textStyle,
            child: Align(alignment: .topLeft, child: batch),
          ),
        ),
      );
      final div = arm == 'div';
      final finder = find.byType(div ? Div : ColoredBox);
      final old = tester.elementList(finder).toList();
      expect(old, hasLength(10));
      final first = old.first;
      count(tester, batch, 'list', arm);
      expect(first.size, const Size(320, 32));
      expect(BenchmarkProbe.eventDispatcherInstantiateCount, div ? 10 : 0);
      scroll.jumpTo(320);
      await tester.pump();
      expect(finder, findsNWidgets(10));
      expect(old.where((e) => e.mounted), isEmpty);
      expect(BenchmarkProbe.eventDispatcherInstantiateCount, div ? 20 : 0);
      expect(BenchmarkProbe.paintControllerInstantiateCount, 0);
      count(tester, batch, 'list', arm, phase: 'scroll');
      Color? color() => div
          ? tester.renderObject<RenderDiv>(finder.first).committedResolvedStyle.box.bgColor
          : tester.widget<ColoredBox>(finder.first).color;
      final rest = color();
      final gesture = await tester.startGesture(const .new(20, 16), kind: .mouse);
      await tester.pump();
      expect(color(), MountCase.ink, reason: arm);
      count(tester, batch, 'list', arm, phase: 'down');
      await gesture.up();
      await tester.pump();
      expect(color(), rest);
      expect(BenchmarkProbe.paintControllerInstantiateCount, 0);
      count(tester, batch, 'list', arm, phase: 'up');
      await tester.pumpWidget(EmptyWidget.instance);
    }
  });
}
