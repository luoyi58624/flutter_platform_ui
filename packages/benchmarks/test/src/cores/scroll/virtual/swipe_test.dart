import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixture.dart';

void main() {
  // JIT 只验位移与工作量。耗时由 profile.dart 在各自的生产 binding 下采集。
  Future<({int builds, int layouts, int mounts})> slide(WidgetTester tester, Scene scene) async {
    final run = ScrollCase(scene, scene == .typed ? 100000 : 1000);
    final approach = Swipe(scene.index * 2 + 1, tester.view.viewId);
    final swipe = Swipe(approach.pointer + 1, tester.view.viewId);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Align(alignment: .topLeft, child: run.tree()),
      ),
    );
    await tester.sendEventToBinding(approach.down);
    for (final dy in approach.leadIn) {
      await tester.sendEventToBinding(approach.move(dy));
      await tester.pump(const .new(milliseconds: 16));
    }
    await tester.sendEventToBinding(approach.up);
    expect(run.controller.offset, Swipe.origin);
    await tester.sendEventToBinding(swipe.down);
    var pixels = Swipe.origin;
    for (final dy in swipe.moves) {
      await tester.sendEventToBinding(swipe.move(dy));
      await tester.pump(const .new(milliseconds: 16));
      pixels -= dy;
      expect(run.controller.offset, closeTo(pixels, .01), reason: '$scene #${swipe.tick}');
      if (swipe.tick == Swipe.warm) run.reset();
    }
    expect(swipe.tick, Swipe.warm + 4 * Swipe.steps);
    expect(pixels, 576);
    if (scene == .typed) {
      // 只约束滑动期，不把挂载时建立类型表的成本混进来。
      expect(run.types, lessThan(128 * 64));
      expect(run.mounts, lessThanOrEqualTo(4));
    }
    await tester.sendEventToBinding(swipe.up);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(run.live, 0);
    expect(run.controller.hasClients, isFalse);
    run.controller.dispose();
    return (builds: run.builds, layouts: run.layouts, mounts: run.mounts);
  }

  for (final (flutter, core) in [(Scene.flutterList, Scene.coreList), (Scene.flutterGrid, Scene.coreGrid)]) {
    testWidgets('$core：相同单指轨迹，行构建、布局和新挂载不超过 Flutter + 2', (tester) async {
      final control = await slide(tester, flutter);
      final sample = await slide(tester, core);
      expect(control.builds, greaterThan(0));
      expect(sample.builds, inInclusiveRange(1, control.builds + 2));
      expect(sample.layouts, inInclusiveRange(1, control.layouts + 2));
      expect(sample.mounts, lessThanOrEqualTo(control.mounts + 2));
    });
  }

  testWidgets('双类型复用：换绑业务行，不在滑动中全量读取类型', (tester) async {
    final result = await slide(tester, .typed);
    expect(result.builds, greaterThan(0));
  });
}
