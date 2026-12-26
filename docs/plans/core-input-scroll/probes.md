# 复现实验：归属、类型读取和输入边界

[结果与局限](evidence.md) · [验收矩阵](acceptance.md)

仅在 `ef141ce` 的隔离副本使用。前两个代码块分别放到 `packages/core_widgets/test/probe_test.dart` 和 `packages/core_widgets/test/bridge2_test.dart`，从该包目录独立运行 `flutter test --no-pub --no-test-assets --concurrency=1 --reporter=expanded test/<文件>`。需要已解析依赖与本副本的有效编译缓存。两组不能共享 binding。第一组断言的是**待删除的旧行为**，不是将来 CI 的正确预期；第二组只是验证 SDK 派发切口，不作为包代码分发。

## A/B　现有事件与回收列表

```dart
import 'package:core_widgets/cores.dart' as c;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/cores/div/support/dispatcher_test_host.dart';

void main() {
  testWidgets('arena dependence', (tester) async {
    for (final mode in ['normal', 'external', 'no-settlement']) {
      final host = DispatcherTestHost.chain();
      final events = <String>[];
      host.leafDispatcher.event = c.Event(
        onTapDown: (_) => events.add('down'),
        onTapUp: (_) => events.add('up'),
        onTapCancel: (_) => events.add('cancel'),
        onTap: (_) => events.add('tap'),
      );
      final pointer = ['normal', 'external', 'no-settlement'].indexOf(mode) + 304;
      final down = PointerDownEvent(pointer: pointer, position: Offset(10, 10), buttons: kPrimaryButton);
      final up = PointerUpEvent(pointer: pointer, position: down.position, timeStamp: Duration(milliseconds: 16));
      final official = EagerGestureRecognizer();
      if (mode == 'external') official.addPointer(down);
      for (final e in [down, up]) {
        host.directLeaf(e);
        if (mode == 'no-settlement') {
          GestureBinding.instance.pointerRouter.route(e);
        } else {
          dispatchTestPointerInput(e);
        }
      }
      print('probe $mode $events');
      if (mode == 'no-settlement') {
        expect(events, ['down', 'up']);
        GestureBinding.instance.gestureArena.close(pointer);
        GestureBinding.instance.gestureArena.sweep(pointer);
        print('probe after-settlement $events');
      }
      expect(events, mode == 'external' ? ['down', 'cancel'] : ['down', 'up', 'tap']);
      await tester.pump(Duration(milliseconds: 300));
      host.dispose();
      official.dispose();
    }
  });
  testWidgets('recycler type lookup', (tester) async {
    tester.view.physicalSize = c.Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final n in [1000, 100000]) {
      var types = 0, slots = 0;
      c.Widget build() => c.Directionality(
        textDirection: c.TextDirection.ltr,
        child: c.Scroll.sliver(
          scrollCacheExtent: c.ScrollCacheExtent.pixels(250),
          slivers: [
            c.SliverList.recycler(
              itemCount: n,
              itemType: (i) {
                types++;
                return i % 2;
              },
              itemBuilder: (_, i) {
                slots++;
                return const c.SizedBox(height: 72);
              },
            ),
          ],
        ),
      );
      await tester.pumpWidget(build());
      print('probe n=$n cold types=$types builds=$slots');
      expect(types, greaterThanOrEqualTo(n));
      types = slots = 0;
      await tester.pumpWidget(build());
      print('probe n=$n rebuild types=$types builds=$slots');
      expect(types, greaterThanOrEqualTo(n));
      await tester.pumpWidget(const c.SizedBox());
    }
  });
}
```

## D/E　专用测试 binding 的对照（含鼠标重命中）

这是第二轮版本，同时复测第一轮的坐标、外部回调与信号应答。将筛选前移到 hitTestInView，用同一原始变换生成新的盒命中记录，让静止帧和按住移动也使用受控路径。保留外来组件作为负控。生产实现不能逐输入事件分配过滤列表、硬编码目标类型、用一个全局布尔值接管任意 view 或无条件禁止平台默认操作。完整要求见[原始输入边界](event.md)。

```dart
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding {
  bool core = true; // 只用于单 view 的对照测试
  @override
  void hitTestInView(HitTestResult result, Offset position, int viewId) {
    if (!core) return super.hitTestInView(result, position, viewId);
    final raw = HitTestResult();
    super.hitTestInView(raw, position, viewId);
    final filtered = BoxHitTestResult.wrap(result);
    for (final entry in raw.path.whereType<BoxHitTestEntry>()) {
      if (entry.target is! _Box) continue;
      filtered.addWithOutOfBandPosition(
        rawTransform: entry.transform!,
        hitTest: (r) {
          r.add(BoxHitTestEntry(entry.target, entry.localPosition));
          return true;
        },
      );
    }
  }

  @override
  void dispatchEvent(PointerEvent event, HitTestResult? hits) {
    super.dispatchEvent(event, hits);
    if (core && event is PointerScrollEvent) event.respond(allowPlatformDefault: false);
  }
}

class _Box extends RenderProxyBox implements MouseTrackerAnnotation {
  int enters = 0, exits = 0;
  @override
  PointerEnterEventListener get onEnter =>
      (_) => enters++;
  @override
  PointerExitEventListener get onExit =>
      (_) => exits++;
  @override
  MouseCursor get cursor => MouseCursor.defer;
  @override
  bool get validForMouseTracker => true;
  final down = <Offset>[];
  int up = 0, wheel = 0;
  @override
  bool hitTestSelf(Offset position) => true;
  @override
  void handleEvent(PointerEvent e, HitTestEntry entry) {
    if (e is PointerDownEvent) down.add(e.localPosition);
    if (e is PointerUpEvent) up++;
    if (e is PointerScrollEvent) wheel++;
  }
}

class _Target extends SingleChildRenderObjectWidget {
  const _Target({required super.child});
  @override
  _Box createRenderObject(BuildContext context) => _Box();
}

void main() {
  final binding = _Binding();
  setUp(() => binding.core = true);
  testWidgets('retain transforms, no foreign recognizer or signal resolver', (t) async {
    int foreignTap = 0, foreignSignal = 0, routed = 0;
    void observe(PointerEvent e) {
      if (e is PointerDownEvent || e is PointerUpEvent || e is PointerScrollEvent) routed++;
    }

    final router = GestureBinding.instance.pointerRouter;
    router.addGlobalRoute(observe);
    addTearDown(() => router.removeGlobalRoute(observe));
    final replies = <bool>[];
    final control = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => foreignTap++,
      child: Listener(behavior: HitTestBehavior.opaque, onPointerSignal: (_) => foreignSignal++),
    );
    Future<void> send() async {
      await t.tapAt(const Offset(32, 40));
      await t.sendEventToBinding(
        PointerScrollEvent(
          position: const Offset(32, 40),
          scrollDelta: const Offset(0, 60),
          onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
        ),
      );
    }

    await t.pumpWidget(
      Padding(
        padding: const EdgeInsets.only(left: 12, top: 8),
        child: _Target(child: control),
      ),
    );
    await send();
    final box = t.renderObject<_Box>(find.byType(_Target));
    expect(box.down, [const Offset(20, 32)]);
    expect([box.up, box.wheel, foreignTap, foreignSignal, routed], [1, 1, 0, 0, 0]);
    expect(replies, [false]);
    binding.core = false;
    await t.pumpWidget(control);
    await send();
    expect([foreignTap, foreignSignal, routed], [1, 1, 3]);
    expect(replies, [false, true]);
  });
  testWidgets('mouse moves and stationary re-hit', (t) async {
    var foreign = 0;
    Widget view(double left) => Padding(
      padding: EdgeInsets.only(left: left),
      child: _Target(child: MouseRegion(onEnter: (_) => foreign++)),
    );
    await t.pumpWidget(view(12));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(2, 2));
    await mouse.moveTo(const Offset(50, 40));
    final box = t.renderObject<_Box>(find.byType(_Target));
    expect([box.enters, foreign], [1, 0]);
    await mouse.down(const Offset(50, 40));
    await mouse.moveTo(const Offset(3, 40));
    await mouse.moveTo(const Offset(50, 40));
    await mouse.up();
    expect([box.enters, box.exits, foreign], [2, 1, 0]);
    await t.pumpWidget(view(80));
    await t.pumpWidget(view(12));
    expect([box.enters, box.exits, foreign], [3, 2, 0]);
    binding.core = false;
    await t.pumpWidget(view(12));
    expect(foreign, 1);
    await mouse.removePointer();
  });
}
```

## F　宿主子类的类型与生命周期

这不是滚动实现。本实验用两个独立 Dart 库验证 `super.virtual` 的参数转发、泛型 State 子类和 `super.install` 组合。按上面的条件在同一隔离副本的 `test/` 下创建以下两个文件，独立运行 `test/contract_test.dart`。只提供最小接口，图形、运动和语义 mixin 均为空壳，不能据此宣称功能已实现。

`api_fixture.dart`：

```dart
import 'package:flutter/widgets.dart';

abstract interface class VirtualSegment {}

class Scroll extends StatefulWidget {
  const Scroll.virtual({super.key, required this.segments});
  final List<VirtualSegment> segments;
  @override
  ScrollState<Scroll> createState() => DefaultScrollState<Scroll>();
}

class ScrollSnapshot {
  ScrollSnapshot(this.pixels, this.max);
  final double pixels, max;
}

class ScrollFeatures {
  final updates = <String, void Function(ScrollSnapshot)>{};
  void observe({required String id, required void Function(ScrollSnapshot) onUpdate}) {
    if (updates.containsKey(id)) throw StateError(id);
    updates[id] = onUpdate;
  }

  void emit(double pixels, double max) {
    for (final callback in updates.values) {
      callback(ScrollSnapshot(pixels, max));
    }
  }
}

class ScrollState<W extends Scroll> extends State<W> {
  final features = ScrollFeatures();
  int installs = 0;
  @override
  void initState() {
    super.initState();
    install(features);
  }

  @protected
  @mustCallSuper
  void install(ScrollFeatures features) {
    installs++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
  @override
  void dispose() {
    features.updates.clear();
    super.dispose();
  }
}

mixin BoxContent<W extends Scroll> on ScrollState<W> {}

mixin RevealFeature<W extends Scroll> on ScrollState<W> {}

mixin KeyboardFeature<W extends Scroll> on ScrollState<W> {}

mixin SemanticsFeature<W extends Scroll> on ScrollState<W> {}

class DefaultScrollState<W extends Scroll> extends ScrollState<W>
    with BoxContent<W>, RevealFeature<W>, KeyboardFeature<W>, SemanticsFeature<W> {}
```

`contract_test.dart`：下列两个 import 组之后、main 之前插入 [scroll.md 第二节](scroll.md) 的整段 Dart 示例（LoadAhead 至 KeyboardPanelState，不导入生产 Scroll）。

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'api_fixture.dart';

// 在这里插入宿主示例。

void main() {
  testWidgets('host mixin retains state, reads current configuration, unregisters', (t) async {
    var first = 0, second = 0;
    await t.pumpWidget(ChatScroll(segments: const [], load: () => first++));
    final state = t.state<ScrollState<ChatScroll>>(find.byType(ChatScroll));
    state.features
      ..emit(870, 1000)
      ..emit(880, 1000);
    expect([first, second], [1, 0]);
    await t.pumpWidget(ChatScroll(segments: const [], load: () => second++));
    expect(t.state(find.byType(ChatScroll)), same(state));
    state.features
      ..emit(900, 1000)
      ..emit(600, 1000)
      ..emit(840, 1000);
    expect([first, second, state.installs], [1, 1, 1]);
    await t.pumpWidget(const SizedBox());
    expect(state.features.updates, isEmpty);
  });
}
```
