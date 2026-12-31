import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show App, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/scroll.dart' show ScrollLayout;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart' show Listener;
import 'package:flutter_test/flutter_test.dart';

class _Preset extends Components {
  const _Preset();

  @override
  ScrollPhysics scrollPhysics(TargetPlatform platform) => const BounceScrollPhysics(alwaysScrollable: true);

  @override
  Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  get overscrollBuilder => null;
}

void main() {
  Future<GlobalKey<ScrollState>> mount(
    WidgetTester tester, {
    TargetPlatform platform = .android,
    Components components = const .new(),
    ScrollPhysics? physics,
    Widget Function({required Axis axis, required double stretchStrength, required Widget child})? overscrollBuilder,
    bool reverse = false,
    bool short = false,
    bool virtual = false,
    Widget? row,
    Future<void> Function()? refresh,
  }) async {
    final driver = GlobalKey<ScrollState>();
    final behavior = const ScrollBehavior().copyWith(platform: platform);
    Components.instance = components;
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: App(
          child: virtual
              ? Scroll(
                  key: driver,
                  physics: physics,
                  scrollBehavior: behavior,
                  children: [
                    VirtualList.builder(
                      itemCount: 10000,
                      itemExtent: 40,
                      itemBuilder: (_, _) => row ?? const SizedBox(),
                    ),
                  ],
                )
              : Scroll(
                  key: driver,
                  physics: physics,
                  overscrollBuilder: overscrollBuilder,
                  scrollBehavior: behavior,
                  reverse: reverse,
                  onRefresh: refresh,
                  children: [SizedBox(height: short ? 40 : 10000, child: row)],
                ),
        ),
      ),
    );
    return driver;
  }

  double stretch(WidgetTester tester) => tester.widget<StretchEffect>(find.byType(StretchEffect)).stretchStrength;

  test('两种物理默认交互速度为 240，拒绝负值和非有限值', () {
    expect(ScrollPhysics.clamp.interactionVelocity, 240);
    expect(ScrollPhysics.bounce.interactionVelocity, 240);
    for (final speed in <double>[-1, .infinity, .nan]) {
      expect(() => ClampScrollPhysics(interactionVelocity: speed), throwsAssertionError);
      expect(() => BounceScrollPhysics(interactionVelocity: speed), throwsAssertionError);
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name} 高速按下只停滚动，低速同一次轻点命中正文且不补发事件', (tester) async {
      final log = <String>[];
      final driver = await mount(
        tester,
        platform: platform,
        virtual: platform == .iOS,
        row: Listener(
          onPointerDown: (_) => log.add('raw'),
          child: Div(
            event: .new(onPointerDown: (_) => log.add('down'), onTap: (_) => log.add('tap')),
          ),
        ),
      );
      final view = find.byType(Scroll);
      final center = tester.getCenter(view);
      final clamp = platform == .android;
      for (final (ms, hit) in [(32, false), (clamp ? 620 : 1150, true), (clamp ? 780 : 1900, true)]) {
        await tester.fling(view, const .new(0, -120), 2000);
        await tester.pump();
        await tester.pump(.new(milliseconds: ms));
        expect(driver.currentState!.isFlinging, isTrue);
        expect(driver.currentState!.velocity, hit ? inExclusiveRange(0, 240) : greaterThan(1000));
        final offset = driver.currentState!.offset;
        log.clear();
        final finger = await tester.startGesture(center);
        expect(driver.currentState!.isScrolling.value, isFalse);
        expect(log, hit ? unorderedEquals(['down', 'raw']) : isEmpty);
        await tester.pump(const .new(milliseconds: 50));
        expect(driver.currentState!.offset, offset);
        await finger.up();
        if (!hit) {
          expect(log, isEmpty);
          await tester.tapAt(center);
        }
        expect(log, unorderedEquals(['down', 'raw', 'tap']));
      }
    });
  }

  testWidgets('自定义交互速度按绝对值判断；低速按下仍能改为拖动，不触发点击', (tester) async {
    final view = find.byType(Scroll);
    for (final (limit, ms, speed, hit) in [
      (0.0, 780, inExclusiveRange(-60, 0), false),
      (100.0, 620, inExclusiveRange(-240, -100), false),
      (400.0, 560, inExclusiveRange(-400, -240), true),
    ]) {
      var downs = 0, taps = 0;
      final key = UniqueKey();
      final driver = await mount(
        tester,
        physics: ClampScrollPhysics(interactionVelocity: limit),
        row: Div(
          key: key,
          style: const .new(onTap: .new(opacity: .5)),
          event: .new(onPointerDown: (_) => downs++, onTap: (_) => taps++),
        ),
      );
      driver.currentState!.jumpTo(2000);
      await tester.pump();
      await tester.fling(view, const .new(0, 120), 2000);
      await tester.pump();
      await tester.pump(.new(milliseconds: ms));
      expect(driver.currentState!.velocity, speed);
      final offset = driver.currentState!.offset;
      downs = 0;
      final finger = await tester.startGesture(tester.getCenter(view));
      expect(downs, hit ? 1 : 0);
      final card = EventEngin.of(tester.renderObject(find.byKey(key)))!;
      expect(card.pressed, hit);
      await tester.pump(const .new(milliseconds: 50));
      expect(card.pressVisible, isFalse, reason: '减速阶段能命中，但还不能确认是点击');
      if (hit) {
        await finger.moveBy(const .new(0, -40));
        await finger.moveBy(const .new(0, -60));
        expect(driver.currentState!.offset, greaterThan(offset));
      }
      await finger.up();
      expect(taps, 0);
      await tester.pump(const .new(milliseconds: 120));
      expect(card.pressVisible, isFalse, reason: '接着拖不能补亮');
    }
  });

  testWidgets('越界仍远时即使速度已低也只接管回弹，可以直接反向拖动', (tester) async {
    var downs = 0;
    final driver = await mount(
      tester,
      platform: .iOS,
      row: Div(event: .new(onPointerDown: (_) => downs++)),
    );
    final center = tester.getCenter(find.byType(Scroll));
    final pull = await tester.startGesture(center);
    await pull.moveBy(const .new(0, 80));
    await pull.up();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 140));
    expect(driver.currentState!.offset, lessThan(-10));
    expect(driver.currentState!.velocity.abs(), lessThan(240));
    await tester.tapAt(center);
    expect(driver.currentState!.isFlinging, isTrue);
    final catchDrag = await tester.startGesture(center);
    await catchDrag.moveBy(const .new(0, -120));
    expect(driver.currentState!.offset, isPositive);
    await catchDrag.up();
    await tester.pumpAndSettle();
    expect(downs, 1);
    await tester.tapAt(center);
    expect(downs, 2);
  });

  testWidgets('回弹末段可直接点击，松手后继续归边；交互速度为零时等到完全停止', (tester) async {
    for (final limit in [240.0, 0.0]) {
      var taps = 0;
      final driver = await mount(
        tester,
        physics: BounceScrollPhysics(interactionVelocity: limit),
        row: Div(event: .new(onTap: (_) => taps++)),
      );
      final center = tester.getCenter(find.byType(Scroll));
      final drag = await tester.startGesture(center);
      await drag.moveBy(const .new(0, 40));
      await drag.moveBy(const .new(0, 100));
      await drag.up();
      await tester.pump();
      await tester.pump(const .new(milliseconds: 420));
      expect(driver.currentState!.offset, inExclusiveRange(-2, 0));
      expect(driver.currentState!.isFlinging, isTrue);
      await tester.tapAt(center);
      expect(taps, limit == 0 ? 0 : 1);
      await tester.pumpAndSettle();
      expect(driver.currentState!.offset, 0);
    }
  });

  testWidgets('手指还没抬起就移除滚动区，取消拖动后不再访问已离树的宿主', (tester) async {
    final driver = await mount(tester);
    final drag = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
    await drag.moveBy(const .new(0, -80));
    expect(driver.currentState!.isDirectDrag, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await drag.up();
    expect(driver.currentState, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('程序滚动、触控板惯性和鼠标滚轮不挡正文点击', (tester) async {
    var taps = 0;
    final driver = await mount(
      tester,
      platform: .windows,
      row: Div(event: .new(onTap: (_) => taps++)),
    );
    final view = find.byType(Scroll);
    final center = tester.getCenter(view);
    await tester.fling(view, const .new(0, -120), 2000);
    final done = driver.currentState!.animateTo(500, duration: const .new(milliseconds: 300));
    await tester.pump();
    expect(driver.currentState!.isDriven, isTrue);
    await tester.tapAt(center);
    expect(taps, 1);
    await done;

    await tester.trackpadFling(view, const .new(0, -120), 2000);
    expect(driver.currentState!.isFlinging, isTrue);
    await tester.tapAt(center, kind: .mouse);
    expect(taps, 2);
    await tester.sendEventToBinding(PointerScrollEvent(position: center, kind: .mouse, scrollDelta: const .new(0, 80)));
    expect(driver.currentState!.isWheeling, isTrue);
    await tester.tapAt(center, kind: .mouse);
    expect(taps, 3);
    await tester.pumpAndSettle();
    await tester.pump(const .new(milliseconds: 500));
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('默认平台、子树、单个列表依次覆盖；短内容可拖不改变回弹算法', (tester) async {
    for (final platform in TargetPlatform.values) {
      final driver = await mount(tester, platform: platform);
      final physics = driver.currentState!.effectivePhysics;
      if (platform == .android || platform == .fuchsia) {
        expect(physics, isA<ClampScrollPhysics>());
        expect(stretch(tester), 0);
      } else {
        expect((physics as BounceScrollPhysics).fast, platform == .macOS);
        expect(find.byType(StretchEffect), findsNothing);
      }
    }
    final short = await mount(tester, components: const _Preset(), short: true);
    expect(short.currentState!.acceptsInput(.vertical), isTrue);
    final drag = await tester.startGesture(const .new(80, 140));
    await drag.moveBy(const .new(0, 60));
    expect(short.currentState!.offset, isNegative);
    await drag.up();
    await tester.pumpAndSettle();
    expect(short.currentState!.offset, 0);

    const local = ClampScrollPhysics(stopVelocity: 15);
    final overridden = await mount(tester, components: const _Preset(), physics: local);
    expect(overridden.currentState!.effectivePhysics, same(local));
    expect(find.byType(StretchEffect), findsNothing);
  });

  testWidgets('列表能单独提供边界 Widget；子树不提供效果时仍可覆盖，不改滚动物理', (tester) async {
    double strength = 0;
    const physics = ClampScrollPhysics();
    final driver = await mount(
      tester,
      components: const _Preset(),
      physics: physics,
      overscrollBuilder: ({required axis, required stretchStrength, required child}) {
        expect(axis, Axis.vertical);
        strength = stretchStrength;
        return SizedBox(key: const ValueKey('effect'), child: child);
      },
    );
    expect(find.byKey(const ValueKey('effect')), findsOneWidget);
    expect(find.byType(StretchEffect), findsNothing);
    final finger = await tester.startGesture(const .new(100, 160));
    await finger.moveBy(const .new(0, 72));
    await tester.pump();
    expect(strength, isPositive);
    expect(driver.currentState!.offset, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(strength, 0);
    expect(driver.currentState!.effectivePhysics, same(physics));
  });

  testWidgets('安卓主段、60 px/s 接点、指数尾段及固定终点与旧曲线一致', (tester) async {
    final state = (await mount(tester)).currentState!;
    final physics = state.effectivePhysics;
    final metrics = state.metricsOf(state.axis)!;
    final rate = math.log(.78) / math.log(.9);
    double duration(double v) => ClampingScrollSimulation(position: 0, velocity: v).x(double.infinity) * rate / v;
    final tau = duration(60) / (rate - 1);
    final join = duration(1800) - duration(60);
    for (final v in [1800.0, -1800.0]) {
      final reference = ClampingScrollSimulation(position: 0, velocity: v);
      final flight = physics.createFling(metrics, v)!;
      for (final t in [0.0, .05, .2, join]) {
        expect(flight.x(t), closeTo(reference.x(t), 1e-8));
        expect(flight.dx(t), closeTo(reference.dx(t), 1e-8));
      }
      expect(flight.dx(join + tau), closeTo(v.sign * 60 / math.e, 1e-8));
      final end = join + math.log(60) * tau;
      expect(flight.isDone(end - .001), isFalse);
      expect(flight.isDone(end + .001), isTrue);
      expect(flight.x(end + .001), closeTo(reference.x(join) + v.sign * 59 * tau, 1e-8));
      expect(flight.x(end + .001), flight.x(end + .02));
    }
    final slow = const ClampScrollPhysics(stopVelocity: 20).createFling(metrics, 30)!;
    expect(slow.x(1), closeTo(10 * tau, 1e-8));
    expect(physics.createFling(metrics, .9), isNull);
    expect(physics.createFling(metrics, 1)!.isDone(0), isTrue);
  });

  testWidgets('同一次 2000 px/s 甩动，真实偏移逐帧匹配安卓、iOS 与 macOS 的轨迹', (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]) {
      final driver = await mount(tester, platform: platform, virtual: true);
      await tester.fling(find.byType(Scroll), const .new(0, -120), 2000);
      final velocity = driver.currentState!.velocity;
      expect(velocity, closeTo(2000, 1));
      final start = driver.currentState!.offset;
      final reference = platform == .android
          ? ClampingScrollSimulation(position: start, velocity: velocity)
          : BouncingScrollSimulation(
              position: start,
              velocity: velocity,
              leadingExtent: 0,
              trailingExtent: driver.currentState!.maxScrollExtent,
              spring: const BouncingScrollPhysics().spring,
              constantDeceleration: platform == .macOS ? 1400 : 0,
            );
      await tester.pump();
      for (var i = 1; i <= 12; i++) {
        await tester.pump(const .new(milliseconds: 16));
        expect(driver.currentState!.offset, closeTo(reference.x(i * .016), .001), reason: '$platform 第 $i 帧');
      }
      await tester.pumpAndSettle();
      if (platform == .iOS) expect(driver.currentState!.offset - start, inInclusiveRange(980, 1000));
      if (platform == .macOS) expect(driver.currentState!.offset - start, lessThan(800));
    }
  });

  testWidgets('iOS 惯性冲出两端后弹回，新的定位命令能立即接管', (tester) async {
    final driver = await mount(tester, platform: .iOS);
    for (final sign in [-1.0, 1.0]) {
      final edge = sign < 0 ? 0.0 : driver.currentState!.maxScrollExtent;
      driver.currentState!.jumpTo(edge - sign * 240);
      await tester.fling(find.byType(Scroll), .new(0, -sign * 100), 2200);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      expect((driver.currentState!.offset - edge) * sign, isPositive);
      if (sign < 0) driver.currentState!.jumpTo(800);
      await tester.pumpAndSettle();
      expect(driver.currentState!.offset, sign < 0 ? 800 : edge);
    }
  });

  testWidgets('安卓上下两端拉伸官方组件，不改变位置；反向列表调换拉伸方向', (tester) async {
    for (final reverse in [false, true]) {
      final driver = await mount(tester, reverse: reverse);
      for (final start in [true, false]) {
        final edge = start ? 0.0 : driver.currentState!.maxScrollExtent;
        driver.currentState!.jumpTo(edge);
        final sign = start != reverse ? 1.0 : -1.0;
        final drag = await tester.startGesture(const .new(200, 300));
        await drag.moveBy(.new(0, sign * 80));
        await tester.pump();
        expect(driver.currentState!.offset, edge);
        expect(stretch(tester) * sign, isPositive);
        await drag.up();
        await tester.pumpAndSettle();
        expect(stretch(tester), 0);
      }
    }
  });

  testWidgets('拉伸明显时只允许继续拖动；回缩末段可直接点中正文及外层效果', (tester) async {
    var effects = 0, downs = 0, taps = 0;
    final driver = await mount(
      tester,
      overscrollBuilder: ({required axis, required stretchStrength, required child}) => Listener(
        onPointerDown: (_) => effects++,
        child: StretchEffect(axis: axis, stretchStrength: stretchStrength, child: child),
      ),
      row: Div(
        event: .new(onPointerDown: (_) => downs++, onTap: (_) => taps++),
      ),
    );
    final center = tester.getCenter(find.byType(Scroll));
    for (var i = 0; i < 3; i++) {
      final drag = await tester.startGesture(center);
      expect((effects, downs, taps), (1, 1, 0));
      await drag.moveBy(const .new(0, 40));
      await drag.moveBy(const .new(0, 90));
      if (i > 0) await tester.pump();
      expect(driver.currentState!.isDirectDrag, isTrue);
      await drag.up();
      // 松手和下一帧之间也不能透传。此时还没有机会重建拉伸组件。
      await tester.tapAt(center);
      expect((effects, downs, taps), (1, 1, 0));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
      expect(driver.currentState!.isScrolling.value, isFalse);
      expect(stretch(tester), isPositive);
    }
    await tester.pump(const .new(milliseconds: 160));
    expect(stretch(tester), isPositive);
    await tester.tapAt(center);
    expect((effects, downs, taps), (2, 2, 1));
    await tester.pumpAndSettle();
    expect(stretch(tester), 0);
  });

  testWidgets('硬边界交互速度为零时，惯性触底后重新定位仍须等待拉伸完全恢复', (tester) async {
    var downs = 0;
    final driver = await mount(
      tester,
      virtual: true,
      physics: const ClampScrollPhysics(interactionVelocity: 0),
      row: Listener(behavior: .opaque, onPointerDown: (_) => downs++),
    );
    final edge = driver.currentState!.maxScrollExtent;
    driver.currentState!.jumpTo(edge - 240);
    await tester.pump();
    final view = find.byType(Scroll);
    final center = tester.getCenter(view);
    await tester.fling(view, const .new(0, -100), 2200);
    expect(downs, 1);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 110));
    expect(driver.currentState!.offset, edge);
    expect(driver.currentState!.isScrolling.value, isFalse);
    driver.currentState!.jumpTo(edge);
    await tester.tapAt(center);
    await tester.pump(const .new(milliseconds: 32));
    expect(stretch(tester), isNegative);
    await tester.tapAt(center);
    await tester.pump(const .new(milliseconds: 260));
    expect(stretch(tester) * driver.currentState!.viewportDimension, inExclusiveRange(-2, 0));
    await tester.tapAt(center);
    expect(downs, 1);
    await tester.pumpAndSettle();
    await tester.tapAt(center);
    expect(downs, 2);
  });

  testWidgets('安卓下拉刷新吃掉拖动余量，惯性触顶只拉伸不刷新', (tester) async {
    var refreshes = 0;
    final driver = await mount(
      tester,
      refresh: () async {
        refreshes++;
      },
    );
    final drag = await tester.startGesture(const .new(200, 200));
    await drag.moveBy(const .new(0, 40));
    await tester.pump();
    expect(stretch(tester), 0);
    await drag.up();
    await tester.pumpAndSettle();
    driver.currentState!.jumpTo(240);
    await tester.fling(find.byType(Scroll), const .new(0, 100), 2200);
    expect(driver.currentState!.offset, isPositive);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 110));
    await tester.pump(const .new(milliseconds: 32));
    expect(driver.currentState!.offset, 0);
    expect(stretch(tester), isPositive);
    await tester.pumpAndSettle();
    expect(stretch(tester), 0);
    expect(refreshes, 0);
  });

  testWidgets('iOS 虚拟列表：越界释放后逐帧回弹；反向快甩直接回到正文', (tester) async {
    final driver = await mount(tester, platform: .iOS, virtual: true);
    final drag = await tester.startGesture(const .new(300, 200));
    await drag.moveBy(const .new(0, 90));
    await drag.moveBy(const .new(0, 40));
    final start = driver.currentState!.offset;
    expect(start, inExclusiveRange(-130, -90));
    await drag.up();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 70));
    expect(driver.currentState!.offset, closeTo(start / 2, .1));
    await tester.pumpAndSettle();
    expect(driver.currentState!.offset, 0);
    final pull = await tester.startGesture(const .new(300, 200));
    await pull.moveBy(const .new(0, 170));
    await pull.up();
    await tester.pump();
    await tester.fling(find.byType(Scroll), const .new(0, -70), 2000);
    expect(driver.currentState!.offset, isNegative);
    await tester.pumpAndSettle();
    expect(driver.currentState!.offset, greaterThan(600));
    expect(driver.currentState!.isScrolling.value, isFalse);
  });

  testWidgets('iOS 反向低速不足以穿回正文时归边；向外连续甩动不放大拉伸', (tester) async {
    final driver = await mount(tester, platform: .iOS);
    final state = driver.currentState!;
    final physics = state.effectivePhysics;
    final drag = await tester.startGesture(const .new(200, 100));
    await drag.moveBy(const .new(0, 180));
    final stretched = state.metricsOf(.vertical)!;
    expect(physics.createFling(stretched, 200), isNull);
    expect(physics.createFling(stretched, 2000), isNotNull);
    expect(physics.releaseVelocity(stretched, -8000, -2000), -8000);
    await drag.up();
    await tester.pumpAndSettle();
    state.jumpTo(500);
    final inside = state.metricsOf(.vertical)!;
    expect(physics.releaseVelocity(inside, 2000, 1000), greaterThan(2000));
    expect(physics.releaseVelocity(inside, -2000, 1000), -2000);
  });
}
