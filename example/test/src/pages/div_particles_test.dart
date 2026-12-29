import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, Slider;
import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/pages/div_particles.dart';
import 'package:example/src/pages/home.dart';
import 'package:flutter/rendering.dart' show RenderDecoratedBox;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('共用时钟在边界反弹，增减数量保留已有节点与位置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const .new(0xffffffff),
        home: HomePage(onOpenTestPage: () {}),
        routes: {'/div-particles': (_) => const DivParticlesPage()},
        pageRouteBuilder: _Particles.route,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == 'Div 粒子压测'));
    await tester.pump();
    await tester.pump();

    final arena = _Particles.key('div-particle-field');
    final particles = find.descendant(of: arena, matching: find.byType(Div));
    final first = _Particles.key('div-particle-0');
    expect(particles, findsNWidgets(100));
    final widget = tester.widget<Div>(first);
    final render = tester.renderObject<RenderDiv>(first);
    expect(widget.style!.animation, isNull);
    expect(widget.style!.transform, isNull);
    double x() => tester.getTopLeft(first).dx - tester.getTopLeft(arena).dx;
    final limit = tester.getSize(arena).width - tester.getSize(first).width;

    // 用位移测速度，只采碰边前后各一帧，不跑一整个动画循环。
    const Duration step = .new(milliseconds: 20);
    final start = x();
    await tester.pump(step);
    final next = x();
    final velocity = (next - start) / step.inMicroseconds;
    expect(velocity.abs(), greaterThan(0));
    final wall = velocity > 0 ? limit : 0;
    final untilWall = ((wall - next) / velocity).round();
    await tester.pump(.new(microseconds: untilWall - step.inMicroseconds));
    final before = x();
    await tester.pump(step);
    final edge = x();
    await tester.pump(step);
    final after = x();
    expect(edge, closeTo(wall, .002));
    expect((edge - before) * (after - edge), lessThan(0));
    expect(after, closeTo(before, .002));

    await _Particles.setCount(tester, 650);
    expect(particles.evaluate(), hasLength(650));
    expect(tester.widget<Div>(first), same(widget));
    expect(tester.renderObject<RenderDiv>(first), same(render));

    final play = _Particles.key('div-particle-playback');
    await tester.tap(play);
    await tester.pump();
    final paused = x();
    await tester.pump(const .new(milliseconds: 130));
    expect(x(), paused);

    await _Particles.setCount(tester, 100);
    expect(particles, findsNWidgets(100));
    expect(x(), paused);
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 32));
    expect(x(), isNot(paused));

    await tester.tap(_Particles.key('back'));
    await tester.pump();
    await tester.pump();
    expect(arena, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('三种小圆点共用圆心，切换中不会重开运动', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const .new(0xffffffff),
        home: const DivParticlesPage(),
        pageRouteBuilder: _Particles.route,
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      ),
    );
    await tester.pumpAndSettle();

    final divMode = _Particles.key('div-particle-mode-div');
    final sizedMode = _Particles.key('div-particle-mode-sizedBox');
    final canvasMode = _Particles.key('div-particle-mode-canvas');
    final play = _Particles.key('div-particle-playback');
    final arena = _Particles.key('div-particle-field');
    final divs = find.descendant(of: arena, matching: find.byType(Div));
    final boxes = find.descendant(of: arena, matching: find.byType(SizedBox));
    final decorated = find.descendant(
      of: arena,
      matching: find.byElementPredicate(
        (element) => element is RenderObjectElement && element.renderObject is RenderDecoratedBox,
      ),
    );
    final painters = find.descendant(of: arena, matching: find.byType(CustomPaint));
    final field = tester.renderObject(arena);
    List<Offset> centers() {
      final recorder = _CentersRecorder();
      field.paint(recorder, .zero);
      return recorder.centers;
    }

    expect(divs, findsNWidgets(100));
    expect(boxes, findsNothing);
    expect(painters, findsNothing);
    expect(tester.widget<Button>(divMode).semanticLabel, 'Div（当前模式）');
    expect(tester.getCenter(canvasMode).dx, greaterThan(tester.getCenter(sizedMode).dx));
    final firstDiv = _Particles.key('div-particle-0');
    expect(tester.widget<Div>(firstDiv).style!.borderRadius, isNotNull);
    final starting = centers();

    // 从运动中间暂停，不在种子初始位置做对照，否则测不出切换是否重播。
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 850));
    await tester.tap(play);
    await tester.pump();
    final parked = centers();
    expect(parked.first, isNot(starting.first));

    await tester.tap(sizedMode);
    await tester.pump();
    expect(tester.widget<Button>(sizedMode).semanticLabel, 'SizedBox（当前模式）');
    expect(tester.renderObject(arena), same(field));
    expect(divs, findsNothing);
    expect(boxes, findsNWidgets(100));
    expect(decorated, findsNWidgets(100));
    expect(
      (tester.renderObject<RenderDecoratedBox>(decorated.first).decoration as BoxDecoration).shape,
      BoxShape.circle,
    );
    expect(painters, findsNothing);
    _Particles.expectCenters(centers(), parked);
    final firstSized = _Particles.key('sized-particle-0');
    final box = tester.widget<SizedBox>(firstSized);

    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 42));
    final moving = centers();
    expect(moving.first, isNot(parked.first));
    expect(tester.widget<SizedBox>(firstSized), same(box));
    await tester.tap(canvasMode);
    await tester.pump();
    expect(tester.widget<Button>(canvasMode).semanticLabel, 'Canvas（当前模式）');
    expect(tester.renderObject(arena), same(field));
    expect(divs, findsNothing);
    expect(boxes, findsNothing);
    expect(decorated, findsNothing);
    expect(painters, findsNWidgets(100));
    _Particles.expectCenters(centers(), moving);

    final firstCanvas = _Particles.key('canvas-particle-0');
    final painted = tester.widget<CustomPaint>(firstCanvas);
    final circles = _CircleRecorder();
    painted.painter!.paint(circles, tester.getSize(firstCanvas));
    expect(circles.count, 1);
    await tester.pump(const .new(milliseconds: 42));
    expect(centers().first, isNot(moving.first));
    expect(tester.widget<CustomPaint>(firstCanvas), same(painted));

    await tester.tap(play);
    await tester.pump();
    final stopped = centers();
    await tester.pump(const .new(milliseconds: 150));
    _Particles.expectCenters(centers(), stopped);
    await tester.tap(divMode);
    await tester.pump();
    expect(tester.widget<Button>(divMode).semanticLabel, 'Div（当前模式）');
    expect(painters, findsNothing);
    expect(divs, findsNWidgets(100));
    _Particles.expectCenters(centers(), stopped);
    expect(tester.takeException(), isNull);
  });
}

abstract final class _Particles {
  static PageRoute<T> route<T>(RouteSettings settings, WidgetBuilder builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
    transitionDuration: .zero,
    reverseTransitionDuration: .zero,
  );

  static Finder key(String name) => find.byKey(.new(name));

  static void expectCenters(List<Offset> actual, List<Offset> expected) {
    expect(actual.length, expected.length);
    var maxError = 0.0;
    for (var i = 0; i < actual.length; i++) {
      maxError = math.max(maxError, (actual[i] - expected[i]).distance);
    }
    expect(maxError, lessThanOrEqualTo(.001));
  }

  /// 用实际轨道换算指定值；即使手动放宽上限，专测也不用挂载全部粒子。
  static Future<void> setCount(WidgetTester tester, double count) async {
    final host = key('div-particle-count');
    final slider = tester.widget<Slider<double>>(host);
    final track = tester.getRect(host);
    final thumb = find.descendant(of: host, matching: key('slider-thumb-0'));
    final inset = tester.getSize(thumb).width / 2;
    final fraction = (count - slider.min) / (slider.max - slider.min);
    await tester.tapAt(.new(track.left + inset + fraction * (track.width - 2 * inset), track.center.dy));
    await tester.pump();
  }
}

class _CentersRecorder extends TestRecordingPaintingContext {
  _CentersRecorder() : super(TestRecordingCanvas());

  final centers = <Offset>[];

  @override
  void paintChild(RenderObject child, Offset offset) => centers.add((child as RenderBox).size.center(offset));
}

class _CircleRecorder extends TestRecordingCanvas {
  int count = 0;

  @override
  void drawCircle(Offset center, double radius, Paint paint) => count++;
}
