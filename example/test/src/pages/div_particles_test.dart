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
    expect(tester.widget<Slider<double>>(_Particles.key('div-particle-count')).max, 1000);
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
    expect(tester.getSize(_Particles.key('div-particle-649')).width, lessThan(tester.getSize(first).width));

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

  testWidgets('粒子持续变形和缩放，暂停与切换画法保留位置、轮廓和颜色', (tester) async {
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
    final style = tester.widget<Div>(firstDiv).style!;
    final size = tester.getSize(firstDiv);
    final rect = Offset.zero & size;
    Path contour() => style.clipPath!.getClip(size);
    final initialTint = style.gradient!.transform!.transform(rect);
    expect(contour().getBounds(), rectMoreOrLessEquals(rect, epsilon: .001));
    expect(_Particles.tips(contour(), size), 0);
    final starting = centers();

    // 第 0 颗每秒经过一个关键形状。半程已收缩变形，整秒时展开为五角星。
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 500));
    expect(contour().getBounds().longestSide, lessThan(size.width * .8));
    await tester.pump(const .new(milliseconds: 500));
    await tester.tap(play);
    await tester.pump();
    final parked = centers();
    expect(parked.first, isNot(starting.first));
    final star = contour();
    expect(_Particles.tips(star, size), 5);
    final tint = style.gradient!.transform!.transform(rect);
    expect(tint, isNot(initialTint));
    await tester.pump(const .new(milliseconds: 230));
    expect(contour().getBounds(), star.getBounds());

    await tester.tap(sizedMode);
    await tester.pump();
    expect(tester.widget<Button>(sizedMode).semanticLabel, 'SizedBox（当前模式）');
    expect(tester.renderObject(arena), same(field));
    expect(divs, findsNothing);
    expect(boxes, findsNWidgets(100));
    expect(decorated, findsNWidgets(100));
    final decoration = tester.renderObject<RenderDecoratedBox>(decorated.first).decoration as ShapeDecoration;
    expect(decoration.shape.getOuterPath(rect).getBounds(), star.getBounds());
    expect(decoration.gradient!.transform!.transform(rect), tint);
    expect(painters, findsNothing);
    _Particles.expectCenters(centers(), parked);
    final firstSized = _Particles.key('sized-particle-0');
    final box = tester.widget<SizedBox>(firstSized);

    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 42));
    final moving = centers();
    final movingShape = decoration.shape.getOuterPath(rect);
    expect(movingShape.getBounds(), isNot(star.getBounds()));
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
    final paths = _PathRecorder();
    painted.painter!.paint(paths, tester.getSize(firstCanvas));
    expect(paths.drawn.single.getBounds(), movingShape.getBounds());
    await tester.pump(const .new(milliseconds: 958));
    painted.painter!.paint(paths, tester.getSize(firstCanvas));
    final rectangle = paths.drawn.last;
    expect(_Particles.tips(rectangle, size), 4);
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
    expect(tester.widget<Div>(firstDiv).style!.clipPath!.getClip(size).getBounds(), rectangle.getBounds());
    _Particles.expectCenters(centers(), stopped);

    // 从矩形继续，依次经过四芒星、六边形、三角形，最后回到圆形。
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    final clipper = tester.widget<Div>(firstDiv).style!.clipPath!;
    for (final tips in [4, 6, 3, 0]) {
      await tester.pump(const .new(seconds: 1));
      expect(_Particles.tips(clipper.getClip(size), size), tips);
    }
    expect(clipper.getClip(size).getBounds(), rectMoreOrLessEquals(rect, epsilon: .001));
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

  /// 沿半径 90% 的同心圆数轮廓尖角，不依赖粒子当前的旋转角。
  static int tips(Path path, Size size) {
    final center = size.center(.zero);
    bool inside(int i) => path.contains(center + Offset.fromDirection(i * math.pi / 90, size.width * .45));
    var previous = inside(0);
    var count = 0;
    for (var i = 1; i <= 180; i++) {
      final current = inside(i);
      if (!previous && current) count++;
      previous = current;
    }
    return count;
  }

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

class _PathRecorder extends TestRecordingCanvas {
  final drawn = <Path>[];

  @override
  void drawPath(Path path, Paint paint) => drawn.add(path);
}
