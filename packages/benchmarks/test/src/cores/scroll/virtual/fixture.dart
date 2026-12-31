import 'package:core_widgets/cores.dart' as core;
import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/layout.dart' show VirtualSegment;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 两边使用相同的 Flutter 行内容，滚动容器、内容段和生产输入入口独立。
enum Scene {
  flutterList,
  coreList,
  flutterFixed,
  coreFixed,
  flutterBox,
  coreBox,
  flutterGrid,
  coreGrid,
  flutterText,
  coreText,
  naturalGrid,
  recycler,
  typed,
  masonry;

  bool get flutter =>
      this == .flutterList ||
      this == .flutterText ||
      this == .flutterGrid ||
      this == .flutterFixed ||
      this == .flutterBox;
  bool get variable => this == .flutterText || this == .coreText || this == .naturalGrid || this == .masonry;
}

/// 一次按住，指尖始终在视口内。预热后从 576 滑至 960 并折返，两档各 32 帧上滑和 32 帧下滑。
class Swipe {
  Swipe(this.pointer, this.viewId);

  static const warm = 12, steps = 32;
  static const origin = 504.0;
  final int pointer, viewId;
  int tick = 0;
  Offset point = const .new(100, 576);

  Duration get stamp => .new(milliseconds: pointer * 4000 + tick * 16);
  PointerDownEvent get down => .new(viewId: viewId, pointer: pointer, position: point, timeStamp: stamp);
  PointerUpEvent get up =>
      .new(viewId: viewId, pointer: pointer, position: point, timeStamp: stamp + const .new(milliseconds: 200));

  /// 先从顶部手滑 504，避免不同布局的首次估高修正改变起点。
  Iterable<double> get leadIn => .generate(warm, (_) => -origin / warm);

  /// 第一帧超过触摸阈值。两端都从按下点计算位移，预热 28 + 11 × 4 = 72。
  Iterable<double> moves({bool forward = false}) sync* {
    yield -28;
    for (var i = 1; i < warm; i++) {
      yield -4;
    }
    if (forward) {
      // 连续向下翻阅，不走回头路。每 8 次移动抬手，下一笔从同一屏幕坐标开始。
      yield* Iterable<double>.generate(steps * 4, (_) => -48);
      return;
    }
    for (final speed in [12.0, 48.0]) {
      final span = (384 / speed).round();
      for (var i = 0; i < steps * 2; i++) {
        yield i ~/ span % 2 == 0 ? -speed : speed;
      }
    }
  }

  PointerMoveEvent move(double dy) {
    tick++;
    final delta = Offset(0, dy);
    point += delta;
    return .new(viewId: viewId, pointer: pointer, position: point, delta: delta, timeStamp: stamp);
  }
}

/// 一次挂载的控制器和工作量。以业务行 RenderBox 统计存活数，不把 recycler 的换绑算成新挂载。
class ScrollCase {
  ScrollCase(this.scene, this.count);

  final Scene scene;
  final int count;
  late final _flutter = ScrollController(keepScrollOffset: false);
  late final _core = GlobalKey<core.ScrollState>();

  bool get attached => scene.flutter ? _flutter.hasClients : _core.currentState != null;
  double get offset => scene.flutter ? _flutter.offset : _core.currentState!.offset;
  double get viewport => scene.flutter ? _flutter.position.viewportDimension : _core.currentState!.viewportDimension;
  void dispose() {
    if (scene.flutter) _flutter.dispose();
  }

  int builds = 0, layouts = 0, mounts = 0, live = 0, types = 0, slots = 0;
  int layoutUs = 0, paintUs = 0;

  /// 各阶段单独清零，live 为当前挂载量，包含未销毁的池内条目。
  void reset() {
    builds = layouts = mounts = types = slots = layoutUs = paintUs = 0;
  }

  Widget _item(BuildContext context, int index) {
    builds++;
    // 无文字的轻行单独报告，区分滑动开销和文字排版，不能替代文字行对照。
    if (scene == .flutterBox || scene == .coreBox) {
      return _RowProbe(
        this,
        child: SizedBox(
          height: 72,
          child: ColoredBox(color: index.isOdd ? const .new(0xFFE6F4FF) : const .new(0xFFF0F6EE)),
        ),
      );
    }
    return _RowProbe(
      this,
      child: SizedBox(
        height: scene.variable ? null : 72,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Text('商品 $index · 自然文本排版', maxLines: 1),
            Text('销量 ${index % 997} · ¥${index % 89 + 10}', maxLines: 1),
            if (scene.variable && index.isOdd) const Text('次日送达'),
          ],
        ),
      ),
    );
  }

  int _type(int index) {
    types++;
    return index % 2;
  }

  /// 相同数据也要随活索引换绑，不能用只创建空壳、不更新内容的 recycler 比 builder。
  Widget _slot(BuildContext context, ValueListenable<int> index) {
    slots++;
    return ValueListenableBuilder<int>(valueListenable: index, builder: (context, value, _) => _item(context, value));
  }

  /// 两端均关闭滚动条，统一视口、缓存、起拖点及物理参数。
  Widget tree() {
    final segment = switch (scene) {
      .flutterFixed => SliverFixedExtentList.builder(itemCount: count, itemExtent: 72, itemBuilder: _item),
      .coreFixed => core.VirtualList.builder(
        scrollCacheExtent: const .pixels(250),
        itemCount: count,
        itemExtent: 72,
        itemBuilder: _item,
      ),
      .flutterList || .flutterText || .flutterBox => SliverList.builder(itemCount: count, itemBuilder: _item),
      .coreList ||
      .coreText ||
      .coreBox => core.VirtualList.builder(scrollCacheExtent: const .pixels(250), itemCount: count, itemBuilder: _item),
      .flutterGrid => SliverGrid.builder(
        itemCount: count,
        itemBuilder: _item,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisExtent: 72),
      ),
      .coreGrid || .naturalGrid => core.VirtualGrid.builder(
        scrollCacheExtent: const .pixels(250),
        crossAxisCount: 2,
        mainAxisExtent: scene == .coreGrid ? 72 : null,
        itemCount: count,
        itemBuilder: _item,
      ),
      .recycler || .typed => core.VirtualList.recycler(
        scrollCacheExtent: const .pixels(250),
        itemCount: count,
        itemType: scene == .typed ? _type : null,
        itemBuilder: _slot,
      ),
      .masonry => core.VirtualMasonry.builder(
        scrollCacheExtent: const .pixels(250),
        crossAxisCount: 2,
        itemCount: count,
        itemBuilder: _item,
      ),
    };
    final timed = _TimedSegment(this, child: segment);
    const physics = ClampingScrollPhysics();
    return DefaultTextStyle(
      style: const .new(fontSize: 15, height: 1.2, color: .new(0xFF18202A)),
      child: SizedBox(
        width: 400,
        height: 600,
        child: scene.flutter
            ? CustomScrollView(
                controller: _flutter,
                dragStartBehavior: .down,
                physics: physics,
                scrollBehavior: const ScrollBehavior().copyWith(scrollbars: false),
                scrollCacheExtent: const .pixels(250),
                slivers: [timed],
              )
            : core.Scroll(
                keepOffset: false,
                key: _core,
                dragStartBehavior: .down,
                physics: .clamp,
                scrollbar: const core.NoScrollbar(),
                children: [timed],
              ),
      ),
    );
  }
}

class _RowProbe extends SingleChildRenderObjectWidget {
  const _RowProbe(this.run, {required super.child});
  final ScrollCase run;

  @override
  _RowBox createRenderObject(BuildContext context) => .new(run);
}

class _RowBox extends RenderProxyBox {
  _RowBox(this.run) {
    run.mounts++;
    run.live++;
  }

  final ScrollCase run;

  @override
  void performLayout() {
    run.layouts++;
    super.performLayout();
  }

  @override
  void dispose() {
    run.live--;
    super.dispose();
  }
}

class _TimedSegment extends SingleChildRenderObjectWidget {
  const _TimedSegment(this.run, {required super.child});
  final ScrollCase run;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      run.scene.flutter ? _RenderSegment(run) : _RenderCoreSegment(run);
}

/// 计时含子树，不逐条启动秒表；同帧若有多次布局修正，累加所有调用。
class _RenderSegment extends RenderProxySliver with _Timed {
  _RenderSegment(this.run);
  @override
  final ScrollCase run;
}

class _RenderCoreSegment extends RenderProxyBox with VirtualSegment, _Timed {
  @override
  bool get lazy => (child! as VirtualSegment).lazy;
  @override
  ScrollCacheExtent? get cacheExtent => (child! as VirtualSegment).cacheExtent;
  @override
  bool get participates => (child! as VirtualSegment).participates;
  @override
  EdgeInsets get insets => (child! as VirtualSegment).insets;
  @override
  int get businessCount => (child! as VirtualSegment).businessCount;
  @override
  set semanticBase(int value) => (child! as VirtualSegment).semanticBase = value;

  _RenderCoreSegment(this.run);
  @override
  bool canPan(double delta) => (child! as VirtualSegment).canPan(delta);
  @override
  final ScrollCase run;

  @override
  void performLayout() {
    super.performLayout();
    correction = (child! as VirtualSegment).correction;
  }
}

mixin _Timed on RenderObject {
  ScrollCase get run;
  final watch = Stopwatch();

  @override
  void performLayout() {
    watch
      ..reset()
      ..start();
    super.performLayout();
    run.layoutUs += watch.elapsedMicroseconds;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    watch
      ..reset()
      ..start();
    super.paint(context, offset);
    run.paintUs += watch.elapsedMicroseconds;
  }
}
