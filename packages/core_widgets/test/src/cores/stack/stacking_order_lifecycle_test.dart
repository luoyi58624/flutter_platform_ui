import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult;
import 'package:flutter_test/flutter_test.dart';

import 'diagnostics.dart';

/// 通过带 key 的真实子项驱动 insert / move / remove，参考顺序只取公开声明和 children 下标。
class _Scene {
  final items = <int>[];
  final layers = <int, int>{};
  final children = <int, Widget>{};

  int insert(int index, int z) {
    final id = children.length;
    children[id] = Div(
      style: Style(width: 20, height: 20),
      event: Event(onTap: (_) {}),
    );
    items.insert(index, id);
    layers[id] = z;
    return id;
  }

  void remove(int index) => layers.remove(items.removeAt(index));

  Future<RenderBox> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Stack(
          children: [
            for (final id in items) Positioned.relative(key: ValueKey(id), zIndex: layers[id]!, child: children[id]!),
          ],
        ),
      ),
    );
    return tester.renderObject<RenderBox>(find.byType(Stack));
  }

  /// 对照完整排序，并验证命中不会落到不可见的负层上。
  void verify(RenderBox stack, String reason) {
    final rank = {for (final (index, id) in items.indexed) id: index};
    final sorted = List<int>.of(items)
      ..sort((a, b) {
        final z = layers[a]!.compareTo(layers[b]!);
        return z == 0 ? rank[a]!.compareTo(rank[b]!) : z;
      });
    final order = <RenderObject>[];
    stack.visitChildren(order.add);
    final expected = [
      for (final id in sorted)
        if (layers[id]! >= 0) order[rank[id]!],
    ];
    expect(stack.debugChildrenInPaintOrder, expected, reason: reason);
    expect(
      stack.debugUsesDefaultLayerOrder,
      items.asMap().entries.every((entry) => sorted[entry.key] == entry.value),
      reason: reason,
    );
    final hit = BoxHitTestResult();
    expect(stack.hitTest(hit, position: Offset(10, 10)), expected.isNotEmpty, reason: reason);
    if (expected.isNotEmpty) expect(hit.path.first.target, same(expected.last), reason: reason);
  }
}

void main() {
  testWidgets('批量清空不残留排序快照、负层计数或旧 child', (tester) async {
    final scene = _Scene()
      ..insert(0, 20)
      ..insert(1, -1)
      ..insert(2, 10);
    final stack = await scene.pump(tester);
    scene.verify(stack, '初次挂载');
    scene.items.clear();
    expect(await scene.pump(tester), same(stack));
    scene.verify(stack, '清空');
    scene.insert(0, 0);
    await scene.pump(tester);
    scene.verify(stack, '重新挂载');
  });

  testWidgets('隐藏状态改变但未换序时，命中、选区和语义同步切换', (tester) async {
    final scene = _Scene()
      ..insert(0, 0)
      ..insert(1, 10);
    for (final z in [0, -1, -2, 0, 0, 11, 12, 10]) {
      scene.layers[0] = z;
      final stack = await scene.pump(tester);
      scene.verify(stack, 'z=$z');
      final semantics = <RenderObject>[];
      stack.visitChildrenForSemantics(semantics.add);
      expect(semantics, stack.debugChildrenInPaintOrder);
    }
  });

  testWidgets('128 个同层节点批量重排直接沿挂载链绘制，不创建排序快照', (tester) async {
    final scene = _Scene();
    for (var i = 0; i < 128; i++) {
      scene.insert(i, 4);
    }
    final stack = await scene.pump(tester);
    scene.items.shuffle(math.Random(17));
    await scene.pump(tester);
    scene.verify(stack, '同层重排');
    expect(stack.debugLayerOrderRebuildCount, 0);
    expect(stack.debugLayerComparisons, 0);
  });

  testWidgets('128 层的单成员换位逐次读取只做局部比较并保持完整次序', (tester) async {
    final scene = _Scene();
    for (var i = 0; i < 128; i++) {
      scene.insert(i, 128 - i);
    }
    final stack = await scene.pump(tester);
    for (var step = 0; step < 100; step++) {
      final comparisons = stack.debugLayerComparisons;
      scene.layers[0] = step.isEven ? 0 : 129;
      await scene.pump(tester);
      scene.verify(stack, '单项换位 $step');
      expect(stack.debugLayerComparisons - comparisons, lessThanOrEqualTo(20));
    }
  });

  for (final batch in [1, 12]) {
    testWidgets('随机挂载、移动、删除、隐藏与换层等价于完整排序，每帧 $batch 次变更', (tester) async {
      final scene = _Scene();
      final random = math.Random(batch == 1 ? 7101 : 8183);
      for (var round = 0; round < (batch == 1 ? 600 : 150); round++) {
        for (var step = 0; step < batch; step++) {
          final items = scene.items;
          final op = items.isEmpty ? 0 : random.nextInt(5);
          switch (op) {
            case 0:
              scene.insert(random.nextInt(items.length + 1), random.nextInt(12) - 3);
            case 1:
              scene.remove(random.nextInt(items.length));
            case 2:
              final child = items.removeAt(random.nextInt(items.length));
              items.insert(random.nextInt(items.length + 1), child);
            case 3:
            case 4:
              scene.layers[items[random.nextInt(items.length)]] = random.nextInt(12) - 3;
          }
        }
        final stack = await scene.pump(tester);
        scene.verify(stack, '第 $round 帧');
      }
    });
  }
}
