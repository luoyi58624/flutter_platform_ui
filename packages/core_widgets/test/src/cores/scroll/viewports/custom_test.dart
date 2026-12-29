import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart'
    show AndroidRefresher, IosRefresher, NoScrollbar, Refresher, Scroll, ScrollState, VirtualList;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 业务内容可以独立请求重排，不依赖 Scroll 重建或父级约束变化。
class _Document extends ChangeNotifier {
  Size content = const .new(800, 1800);
  Offset correction = .zero;
  int builds = 0, layouts = 0, signals = 0, presses = 0;
  final commits = <(Offset, bool, Offset)>[];
  late Offset painted;
  void Function(ScrollState)? onLayout, onPaint;

  void resize(Size size, {Offset correction = .zero}) {
    content = size;
    this.correction = correction;
    notifyListeners();
  }
}

class _Window extends SingleChildRenderObjectWidget {
  const _Window(this.state, this.document, {super.key, required super.child});

  final ScrollState state;
  final _Document document;

  @override
  _RenderWindow createRenderObject(BuildContext context) => _RenderWindow(state, document);

  @override
  void updateRenderObject(BuildContext context, _RenderWindow renderObject) => renderObject.bind(state, document);
}

/// 只依赖公开 State 的普通盒子。只排版一个 20×20 的可点击标记，滚动时自己投影。
class _RenderWindow extends RenderProxyBox {
  _RenderWindow(this._state, this._document) {
    _directions = _currentDirections;
  }

  ScrollState _state;
  _Document _document;
  late (Axis, AxisDirection?, AxisDirection?) _directions;
  (Axis, AxisDirection?, AxisDirection?) get _currentDirections =>
      (_state.axis, _state.axisDirectionOf(.horizontal), _state.axisDirectionOf(.vertical));

  void _listen() {
    _state.offset2DListenable.addListener(_move);
    _document.addListener(markNeedsLayout);
  }

  void _unlisten() {
    _state.offset2DListenable.removeListener(_move);
    _document.removeListener(markNeedsLayout);
  }

  void bind(ScrollState state, _Document document) {
    final changed = state != _state || document != _document;
    if (!changed && _directions == _currentDirections) return;
    if (changed && attached) _unlisten();
    _state = state;
    _document = document;
    _directions = _currentDirections;
    if (changed && attached) _listen();
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _unlisten();
    super.detach();
  }

  void _move() {
    _document.signals++;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(const BoxConstraints.tightFor(width: 20, height: 20));
    _document.layouts++;
    _document.onLayout?.call(_state);
    final correction = _document.correction;
    _document.correction = .zero;
    for (var pass = 0; pass < 4; pass++) {
      final before = _state.offset2D;
      final stable = _state.applyDimensions(
        viewportSize: size,
        contentSize: _document.content,
        correction: pass == 0 ? correction : .zero,
      );
      _document.commits.add((before, stable, _state.offset2D));
      if (stable) return;
    }
    throw StateError('视口未收敛：${_document.commits}');
  }

  /// 标记在正文 (440,740)，缩短时贴近内容末端。绘制、命中和语义共享同一变换。
  Offset get _origin {
    final content = _document.content;
    final xy = _state.offset2D;
    final x = _directions.$2 == .left ? size.width - content.width + xy.dx : -xy.dx;
    final y = _directions.$3 == .up ? size.height - content.height + xy.dy : -xy.dy;
    return .new(x + math.min(440.0, content.width - 20), y + math.min(740.0, content.height - 20));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _document.painted = _origin;
    _document.onPaint?.call(_state);
    context.paintChild(child!, offset + _origin);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: _origin,
    position: position,
    hitTest: (result, point) => child!.hitTest(result, position: point),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final delta = _origin;
    transform.translateByDouble(delta.dx, delta.dy, 0, 1);
  }
}

/// 正文起边各有 40px 的冻结带；显露时把标记放进无遮挡区域。
class _PinnedWindow extends _Window {
  const _PinnedWindow(super.state, super.document, {required super.child});

  @override
  _RenderWindow createRenderObject(BuildContext context) => _RenderPinnedWindow(state, document);
}

class _RenderPinnedWindow extends _RenderWindow implements RenderAbstractViewport {
  _RenderPinnedWindow(super.state, super.document);

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final box = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    final x = axis == .horizontal;
    final room = (x ? size.width - box.width : size.height - box.height) - 40;
    final delta = (x ? box.left : box.top) - 40 - room * alignment;
    return .new(
      offset: (x ? _state.offset2D.dx : _state.offset2D.dy) + delta,
      rect: box.shift(x ? .new(-delta, 0) : .new(0, -delta)),
    );
  }
}

void main() {
  const marker = ValueKey('marker');
  final target = find.byKey(marker);
  late _Document document;
  late GlobalKey<ScrollState> key;
  setUp(() {
    document = _Document();
    addTearDown(document.dispose);
    key = GlobalKey<ScrollState>();
  });

  Widget host(Widget child, {TextDirection direction = .ltr}) => Directionality(
    textDirection: direction,
    child: Center(child: SizedBox(width: 300, height: 500, child: child)),
  );

  Widget window(ScrollState state, {Key? root, Widget? child}) => _Window(
    state,
    document,
    key: root,
    child:
        child ??
        Listener(
          key: marker,
          behavior: .opaque,
          onPointerDown: (_) => document.presses++,
          child: const ColoredBox(color: .new(0xff4277ff)),
        ),
  );

  Scroll custom({
    Key? owner,
    Key? root,
    Axis? axis = .vertical,
    bool cross = true,
    bool reverse = false,
    bool pin = false,
    bool decorate = false,
    Widget Function(ScrollState state)? build,
    Refresher? refresher,
    Future<void> Function()? onRefresh,
  }) => Scroll.viewport(
    key: owner ?? key,
    scrollAxis: axis,
    overflowX: cross && axis == .vertical,
    overflowY: cross && axis == .horizontal,
    reverse: reverse,
    pinToEnd: pin,
    physics: .clamp,
    scrollbar: const NoScrollbar(),
    refresher: refresher,
    onRefresh: onRefresh,
    viewportBuilder: (context, state) {
      document.builds++;
      expect(Scroll.of(context), same(state));
      return build?.call(state) ?? window(state, root: root);
    },
    builder: decorate
        ? (context, viewport) {
            expect(Scroll.of(context), same(key.currentState));
            return Padding(padding: const .symmetric(horizontal: 10), child: viewport);
          }
        : null,
  );

  Offset screen(WidgetTester tester) => tester.getTopLeft(target) - tester.getTopLeft(find.byKey(key));

  testWidgets('绘制边界不屏蔽自定义视口两轴的冻结带显露协议', (tester) async {
    await tester.pumpWidget(
      host(
        custom(
          build: (state) => RepaintBoundary(
            child: _PinnedWindow(state, document, child: const SizedBox(key: marker)),
          ),
        ),
      ),
    );
    final state = key.currentState!;
    await state.ensureVisible(tester.element(target), alignment: 0);
    await tester.pump();
    expect(screen(tester), const Offset(40, 40));
    await state.scrollTo(x: 500, y: 900);
    await tester.pump();
    tester.renderObject(target).showOnScreen();
    await tester.pump();
    expect(screen(tester), const Offset(40, 40));
  });

  testWidgets('公开 State 同时驱动显露、绘制与命中，纯滚动不重新创建窗口或排版正文', (tester) async {
    await tester.pumpWidget(host(custom()));
    final state = key.currentState!;
    expect(state.dimensionsOf(.horizontal), (viewport: 300.0, min: 0.0, max: 500.0));
    expect(state.dimensionsOf(.vertical), (viewport: 500.0, min: 0.0, max: 1300.0));
    expect(screen(tester), const Offset(440, 740));
    expect(target.hitTestable(), findsNothing);
    final work = (document.builds, document.layouts);
    await state.ensureVisible(tester.element(target));
    await tester.pump();
    expect(state.offset2D, const Offset(160, 260));
    expect(screen(tester), const Offset(280, 480));
    expect(document.painted, screen(tester));
    expect(target.hitTestable(), findsOneWidget);
    await tester.tap(target);
    expect(document.presses, 1);
    await state.scrollBy(x: 3, y: 3);
    await tester.pump();
    expect(screen(tester), const Offset(277, 477));
    expect(document.painted, screen(tester));
    await Scroll.reveal(tester.element(target), alignment: .5);
    await tester.pump();
    expect(state.offset2D, const Offset(300, 500));
    expect(screen(tester), const Offset(140, 240));
    expect(target.hitTestable(), findsOneWidget);
    expect((document.builds, document.layouts), work);
  });

  testWidgets('外框装饰改变真实窗口，最短显露按内框计算，不多平移一次', (tester) async {
    await tester.pumpWidget(host(custom()));
    final state = key.currentState!;
    await tester.pumpWidget(host(custom(decorate: true)));
    expect(key.currentState, same(state));
    expect(state.dimensionsOf(.horizontal)!.viewport, 280);
    await state.ensureVisible(tester.element(target));
    await tester.pump();
    expect(state.offset2D, const Offset(180, 260));
    expect(screen(tester), const Offset(270, 480));
    expect(target.hitTestable(), findsOneWidget);
    await tester.pumpWidget(host(custom()));
    expect(state.dimensionsOf(.horizontal)!.viewport, 300);
  });

  testWidgets('正文独立重排：两轴同帧夹断，立即重读最终坐标，通知不泄漏中间值', (tester) async {
    final moves = <Axis>[], metrics = <Axis>[];
    await tester.pumpWidget(
      host(
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) {
            if (n.depth == 0) metrics.add(n.metrics.axis);
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n is ScrollUpdateNotification) moves.add(n.metrics.axis);
              return false;
            },
            child: custom(),
          ),
        ),
      ),
    );
    final state = key.currentState!;
    await state.scrollTo(x: 420, y: 1100);
    await tester.pump();
    final builds = document.builds;
    final history = <Offset>[];
    state.offset2DListenable.addListener(() => history.add(state.offset2DListenable.value));
    moves.clear();
    metrics.clear();
    document.commits.clear();
    document.resize(const .new(350, 650));
    await tester.pump();
    expect(document.builds, builds);
    const end = Offset(50, 150);
    expect(document.commits.take(2), [(const Offset(420, 1100), false, end), (end, true, end)]);
    expect(state.offset2D, end);
    expect(history, [end]);
    expect(metrics, unorderedEquals(Axis.values));
    expect(moves, isEmpty);
    expect(document.painted, const Offset(280, 480));
    expect(screen(tester), document.painted);
    expect(target.hitTestable(), findsOneWidget);
    await tester.tap(target);
    expect(document.presses, 1);

    // 只有副轴改变也必须返回 false；主轴超出范围的修正夹回原值后则为 true。
    document.commits.clear();
    metrics.clear();
    document.resize(document.content, correction: const .new(-12, 0));
    await tester.pump();
    const left = Offset(38, 150);
    expect(document.commits.take(2), [(end, false, left), (left, true, left)]);
    expect(history, [end, left]);
    document.commits.clear();
    document.resize(document.content, correction: const .new(0, 25));
    await tester.pump();
    expect(document.commits.first, (left, true, left));
    expect(history, [end, left]);
    expect(metrics, isEmpty);
    expect(moves, isEmpty);
  });

  testWidgets('真实布局拒绝非法几何，零尺寸合法，paint 和其他宿主不能向本层提交', (tester) async {
    var checked = false, painted = false;
    document.onLayout = (state) {
      const Size zero = .zero;
      for (final bad in [const Size(-1, 200), const Size(0, double.nan), const Size(double.infinity, 0)]) {
        expect(() => state.applyDimensions(viewportSize: bad, contentSize: zero), throwsArgumentError);
        expect(() => state.applyDimensions(viewportSize: zero, contentSize: bad), throwsArgumentError);
      }
      expect(
        () => state.applyDimensions(viewportSize: zero, contentSize: zero, correction: const .new(double.infinity, 0)),
        throwsArgumentError,
      );
      expect(state.hasDimensions, isFalse);
      expect(state.applyDimensions(viewportSize: zero, contentSize: zero), isTrue);
      expect(state.maxScrollExtent, 0);
      checked = true;
    };
    document.onPaint = (state) {
      expect(state.applyDimensions(viewportSize: .zero, contentSize: .zero), isFalse);
      painted = true;
    };
    await tester.pumpWidget(host(custom()));
    final first = key.currentState!;
    expect(checked && painted, isTrue);
    expect(first.maxScrollExtent, 1300);
    document.onLayout = (state) {
      if (state != first) {
        checked = first.applyDimensions(viewportSize: .zero, contentSize: .zero);
      }
    };
    await tester.pumpWidget(
      host(
        Stack(
          fit: .expand,
          children: [
            custom(),
            custom(owner: GlobalKey()),
          ],
        ),
      ),
    );
    expect(checked, isFalse);
    expect(first.maxScrollExtent, 1300);
  });

  testWidgets('pinToEnd 以测量校正前的位置判定是否贴尾', (tester) async {
    await tester.pumpWidget(host(custom(pin: true)));
    final state = key.currentState!;
    state.jumpTo(1290);
    document.resize(const .new(800, 2000), correction: const .new(0, 20));
    await tester.pump();
    expect(state.offset, 1310);
    await state.scrollToEnd();
    document.resize(const .new(800, 2100), correction: const .new(0, -20));
    await tester.pump();
    expect(state.offset, 1600);
  });

  for (final padded in [false, true]) {
    testWidgets('同一正文增删绘制边界不丢尺寸、候选位置或监听，也不强制重排 padded=$padded', (tester) async {
      final body = GlobalKey();
      Widget page(bool wrap) => host(
        custom(
          build: (state) {
            final content = window(state, root: padded ? null : body, child: const SizedBox.expand());
            final child = padded ? Padding(key: body, padding: .zero, child: content) : content;
            return wrap ? RepaintBoundary(child: child) : child;
          },
        ),
      );
      await tester.pumpWidget(page(false));
      final state = key.currentState!;
      final listener = state.offset2DListenable;
      final render = body.currentContext!.findRenderObject();
      await state.scrollTo(x: 40, y: 90);
      await tester.pump();
      final layouts = document.layouts;
      for (final wrap in [true, false]) {
        await tester.pumpWidget(page(wrap));
        expect(body.currentContext!.findRenderObject(), same(render));
        expect(state.offset2DListenable, same(listener));
        expect(state.maxScrollExtent, 1300);
        expect(state.dimensionsOf(.horizontal)!.max, 500);
        expect(state.offset2D, const Offset(40, 90));
        expect(document.layouts, layouts);
      }
    });
  }

  testWidgets('装饰器独立收起窗口后当帧清除行程，插回静态根不继承旧运动', (tester) async {
    final present = ValueNotifier(true);
    addTearDown(present.dispose);
    Widget page(bool real) => host(
      Scroll.viewport(
        key: key,
        overflowX: true,
        viewportBuilder: (_, state) => real ? window(state) : const SizedBox.expand(),
        builder: (_, viewport) => ValueListenableBuilder(
          valueListenable: present,
          builder: (_, active, _) => active ? viewport : const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpWidget(page(true));
    final state = key.currentState!;
    state.jumpTo(90);
    final motion = state.animateTo(600, duration: const .new(seconds: 1));
    await tester.pump();
    present.value = false;
    await tester.pump();
    expect(state.hasDimensions, isFalse);
    expect(state.dimensions.value, isNull);
    expect(state.dimensionsOf(.horizontal), isNull);
    expect(state.isScrolling.value, isFalse);
    await motion;
    present.value = true;
    await tester.pumpWidget(page(false));
    expect(state.hasDimensions, isFalse);
    expect(state.maxScrollExtent, 0);
    await tester.pumpWidget(page(true));
    expect(state.maxScrollExtent, 1300);
  });

  testWidgets('显露未测量的内层时跳过两轴，仍能定位外层，后续不继承虚假像素', (tester) async {
    final outer = GlobalKey<ScrollState>();
    Widget page(bool real) => host(
      Scroll(
        key: outer,
        children: [
          const SizedBox(height: 700),
          SizedBox(
            height: 500,
            child: real
                ? custom()
                : custom(
                    build: (_) => const Center(child: SizedBox(key: marker, width: 20, height: 20)),
                  ),
          ),
          const SizedBox(height: 500),
        ],
      ),
    );
    await tester.pumpWidget(page(false));
    final state = key.currentState!;
    await Scroll.reveal(tester.element(target));
    await tester.pump();
    expect(state.offset2D, Offset.zero);
    expect(outer.currentState!.offset, 940);
    await tester.pumpWidget(page(true));
    expect(state.offset2D, Offset.zero);
  });

  testWidgets('无尺寸的静态根不能猜行程；布局外、替换前和卸载后的迟到提交均无效', (tester) async {
    Widget empty() => host(custom(build: (_) => const SizedBox.expand()));
    await tester.pumpWidget(empty());
    final state = key.currentState!;
    expect(state.hasDimensions, isFalse);
    expect(state.dimensionsOf(.horizontal), isNull);
    await state.scrollTo(x: 80, y: 90);
    expect(state.offset2D, Offset.zero);
    await tester.pumpWidget(host(custom()));
    expect(key.currentState, same(state));
    expect(state.hasDimensions, isTrue);
    state.jumpTo(90);
    bool lateCommit() => state.applyDimensions(viewportSize: const .new(30, 50), contentSize: const .new(900, 900));
    expect(lateCommit(), isFalse);
    expect(state.maxScrollExtent, 1300);
    bool? stale;
    WidgetsBinding.instance.addPostFrameCallback((_) => stale = lateCommit());
    await tester.pumpWidget(empty());
    expect(stale, isFalse);
    expect(state.hasDimensions, isFalse);
    expect(state.dimensions.value, isNull);
    expect(state.dimensionsOf(.horizontal), isNull);
    final candidate = state.offset2D;
    state.jumpTo(300);
    expect(state.offset2D, candidate);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(state.mounted, isFalse);
    expect(lateCommit(), isFalse);
  });

  for (final boundary in [false, true]) {
    testWidgets('只替换回调子树的渲染根也断开旧动画和尺寸，普通闭包重建则保留绑定 boundary=$boundary', (tester) async {
      final show = ValueNotifier(true);
      addTearDown(show.dispose);
      Widget page() => host(
        custom(
          build: (state) {
            final body = ValueListenableBuilder(
              valueListenable: show,
              builder: (_, active, _) => active ? window(state) : const SizedBox.expand(),
            );
            return boundary ? RepaintBoundary(child: body) : body;
          },
        ),
      );
      await tester.pumpWidget(page());
      final state = key.currentState!;
      final listener = state.offset2DListenable;
      final root = tester.renderObject(find.byType(_Window));
      state.jumpTo(90);
      await tester.pumpWidget(page());
      expect(state.offset2DListenable, same(listener));
      expect(tester.renderObject(find.byType(_Window)), same(root));
      expect(state.maxScrollExtent, 1300);
      expect(state.offset, 90);
      var completed = false;
      unawaited(state.animateTo(600, duration: const .new(seconds: 1)).then<void>((_) => completed = true));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      expect(state.isScrolling.value, isTrue);
      show.value = false;
      await tester.pump();
      expect(root.attached, isFalse);
      expect(state.hasDimensions, isFalse);
      expect(state.dimensions.value, isNull);
      expect(state.isScrolling.value, isFalse);
      expect(completed, isTrue);
      final signals = document.signals;
      final before = state.offset2D;
      await tester.pump(const .new(seconds: 1));
      expect(state.offset2D, before);
      expect(document.signals, signals);
      show.value = true;
      await tester.pump();
      expect(state.hasDimensions, isTrue);
      state.jumpBy(15);
      expect(document.signals, signals + 1);
    });
  }

  testWidgets('GlobalKey 移接真实窗口到另一个宿主，只接收新 State 的位移', (tester) async {
    final root = GlobalKey();
    await tester.pumpWidget(host(custom(root: root)));
    final box = root.currentContext!.findRenderObject();
    final old = key.currentState!;
    old.jumpTo(90);
    await tester.pump();
    final next = GlobalKey<ScrollState>();
    await tester.pumpWidget(host(custom(root: root, owner: next)));
    expect(root.currentContext!.findRenderObject(), same(box));
    expect(old.mounted, isFalse);
    final state = next.currentState!;
    expect(state.offset2D, Offset.zero);
    expect(state.maxScrollExtent, 1300);
    expect(old.applyDimensions(viewportSize: .zero, contentSize: .zero), isFalse);
    final before = document.signals;
    state.jumpTo(320);
    await tester.pump();
    expect(document.signals, before + 1);
    expect(document.painted, const Offset(440, 420));
  });

  testWidgets('同一 State 改轴和方向，未启用的轴不因正文巨大而产生行程', (tester) async {
    await tester.pumpWidget(host(custom(cross: false)));
    final state = key.currentState!;
    final root = tester.renderObject(find.byType(_Window));
    expect(state.dimensionsOf(.horizontal), isNull);
    await state.scrollTo(x: 100);
    expect(state.offset2D, Offset.zero);
    await tester.pumpWidget(host(custom(axis: .horizontal), direction: .rtl));
    expect(key.currentState, same(state));
    expect(state.axis, Axis.horizontal);
    expect(state.axisDirection, AxisDirection.left);
    expect(state.maxScrollExtent, 500);
    await state.scrollTo(x: 100, y: 700);
    await tester.pump();
    expect(screen(tester), const Offset(40, 40));
    expect(target.hitTestable(), findsOneWidget);
    await tester.pumpWidget(host(custom(axis: .horizontal, reverse: true, cross: false), direction: .rtl));
    expect(tester.renderObject(find.byType(_Window)), same(root));
    expect(state.axisDirection, AxisDirection.right);
    expect(state.dimensionsOf(.vertical), isNull);
    state.jumpTo(200);
    await tester.pump();
    expect(state.offset2D, const Offset(200, 0));
    expect(screen(tester), const Offset(240, 740));
    expect(target.hitTestable(), findsNothing);
    document.resize(.zero);
    await tester.pump();
    expect(state.hasDimensions, isTrue);
    expect(state.maxScrollExtent, 0);
    expect(state.offset2D, Offset.zero);
  });

  testWidgets('同一自定义窗口纵向锁轴与自由拖动分别消费手势', (tester) async {
    await tester.pumpWidget(host(custom()));
    final state = key.currentState!;
    await state.scrollTo(x: 40, y: 90);
    await tester.pump();
    for (final free in [false, true]) {
      if (free) {
        await state.scrollTo(x: 0, y: 0);
        await tester.pumpWidget(host(custom(axis: null)));
      }
      final drag = await tester.startGesture(tester.getCenter(find.byKey(key)));
      await drag.moveBy(const .new(-40, -80));
      await tester.pump();
      expect(state.offset2D, free ? const Offset(40, 80) : const Offset(40, 170));
      expect(screen(tester), const Offset(440, 740) - state.offset2D);
      await drag.cancel();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('同 key 三种构造两两切换：保留候选偏移、清掉旧行请求，只有混排拥有列表', (tester) async {
    Widget mixed() => Scroll(
      key: key,
      physics: .clamp,
      scrollbar: const NoScrollbar(),
      children: [
        const SizedBox(height: 60),
        VirtualList.builder(itemCount: 2000, itemExtent: 40, itemBuilder: (_, index) => SizedBox(key: ValueKey(index))),
      ],
    );
    Widget single() =>
        Scroll.single(key: key, physics: .clamp, scrollbar: const NoScrollbar(), child: const SizedBox(height: 900));
    await tester.pumpWidget(host(mixed()));
    final state = key.currentState!;
    final pending = state.jumpToIndex(500);
    await tester.pump();
    expect(await pending, isTrue);
    expect(state.offset, 20060);
    expect(tester.getTopLeft(find.byKey(const ValueKey(500))).dy, tester.getTopLeft(find.byKey(key)).dy);

    Future<void> change(Widget child, double max, {bool list = false}) async {
      final before = state.offset;
      final old = state.hasList() ? state.jumpToIndex(700) : null;
      await tester.pumpWidget(host(child));
      if (old != null) expect(await old, isFalse);
      expect(key.currentState, same(state));
      expect(state.maxScrollExtent, max);
      expect(state.offset, math.min(before, max));
      expect(state.hasList(), list);
      if (!list) expect(await state.jumpToIndex(0), isFalse);
    }

    await change(single(), 400);
    await change(custom(cross: false), 1300);
    await change(mixed(), 79560, list: true);
    await change(custom(cross: false), 1300);
    state.jumpTo(1000);
    await change(single(), 400);
    await change(mixed(), 79560, list: true);
  });

  for (final single in [false, true]) {
    testWidgets('非混排构造不冒领后代 Scroll 的行命令 single=$single', (tester) async {
      final inner = GlobalKey<ScrollState>();
      final list = Scroll(
        key: inner,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [VirtualList.builder(itemCount: 100, itemExtent: 20, itemBuilder: (_, _) => const SizedBox())],
      );
      await tester.pumpWidget(
        host(
          single
              ? Scroll.single(
                  key: key,
                  child: SizedBox(height: 140, child: list),
                )
              : custom(build: (state) => window(state, child: list)),
        ),
      );
      final state = key.currentState!;
      expect(state.hasList(), isFalse);
      expect(inner.currentState!.hasList(), isTrue);
      inner.currentState!.jumpTo(200);
      await tester.pump();
      final request = state.jumpToIndex(25);
      state.notifyItemsInserted(0, 2);
      await tester.pump();
      expect(await request, isFalse);
      expect(inner.currentState!.offset, 200);
      state.notifyItemsRemoved(0, 1);
      await tester.pump();
      expect(inner.currentState!.offset, 200);
    });
  }

  for (final ios in [false, true]) {
    testWidgets('程序刷新确实挂载到自定义窗口，请求不重复，占位只计一次 ios=$ios', (tester) async {
      final done = Completer<void>();
      var calls = 0;
      final Refresher refresher = ios ? const IosRefresher() : const AndroidRefresher();
      await tester.pumpWidget(
        host(
          custom(
            refresher: refresher,
            onRefresh: () {
              calls++;
              return done.future;
            },
          ),
        ),
      );
      final state = key.currentState!;
      final start = screen(tester);
      final request = state.showRefresh();
      expect(state.showRefresh(), same(request));
      await tester.pump();
      await tester.pump(const .new(seconds: 1));
      expect(calls, 1);
      final gap = ios ? refresher.refreshingExtent : 0.0;
      expect(screen(tester), start + Offset(0, gap));
      expect(state.maxScrollExtent, 1300 + gap);
      expect(state.dimensionsOf(.horizontal)!.max, 500);
      done.complete();
      await tester.pumpAndSettle();
      await request;
      expect(screen(tester), start);
      expect(state.maxScrollExtent, 1300);
    });
  }

  testWidgets('进行中刷新跨三构造只发起一次；换配置、关闭和卸载后迟到完成均不复活', (tester) async {
    final first = Completer<void>(), late = Completer<void>();
    var calls = 0;
    Future<void> request() => ++calls == 1 ? first.future : late.future;
    const ios = IosRefresher(), android = AndroidRefresher();
    await tester.pumpWidget(
      host(Scroll(key: key, refresher: ios, onRefresh: request, children: const [SizedBox(height: 1800)])),
    );
    final state = key.currentState!;
    final pending = state.showRefresh();
    await tester.pump();
    await tester.pump(const .new(seconds: 1));
    expect(state.maxScrollExtent, 1300 + ios.refreshingExtent);
    state.jumpTo(120);
    await tester.pump();
    await tester.pumpWidget(
      host(Scroll.single(key: key, refresher: ios, onRefresh: request, child: const SizedBox(height: 1800))),
    );
    expect(state.showRefresh(), same(pending));
    expect(state.maxScrollExtent, 1300 + ios.refreshingExtent);
    expect(state.offset, 120);
    await tester.pumpWidget(host(custom(onRefresh: request, refresher: android)));
    expect(state.showRefresh(), same(pending));
    expect(calls, 1);
    expect(state.maxScrollExtent, 1300);
    expect(state.offset, 120 - ios.refreshingExtent);
    state.closeRefresh();
    await tester.pumpAndSettle();
    final next = state.showRefresh();
    expect(calls, 2);
    first.complete();
    await tester.pump();
    await pending;
    expect(state.showRefresh(), same(next));
    await tester.pumpWidget(const SizedBox.shrink());
    late.complete();
    await tester.pump();
    await next;
    expect(tester.takeException(), isNull);
  });

  testWidgets('自定义窗口卸载再挂载，PageStorage 恢复两轴及实际投影', (tester) async {
    final bucket = PageStorageBucket();
    Widget page() => host(
      PageStorage(
        bucket: bucket,
        child: KeyedSubtree(key: const PageStorageKey('document'), child: custom()),
      ),
    );
    await tester.pumpWidget(page());
    final old = key.currentState!;
    await old.scrollTo(x: 200, y: 320);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(page());
    expect(key.currentState, isNot(same(old)));
    expect(key.currentState!.offset2D, const Offset(200, 320));
    expect(screen(tester), const Offset(240, 420));
    expect(target.hitTestable(), findsOneWidget);
  });
}
