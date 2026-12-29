import 'package:core_widgets/base_widgets.dart' show Button, Slider;
import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Transform;
import 'package:example/src/pages/div_particles.dart';
import 'package:example/src/pages/home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('粒子实打实撞边反弹，调到 1000 不重置原节点，暂停保留位置', (tester) async {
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
    double x() => _Particles.dx(render.committedResolvedStyle.box.transform!);

    final width = tester.getSize(arena).width - tester.getSize(first).width;
    final motion = widget.style!.animation!.single;
    final bounce = motion.keyframes.entries.firstWhere((entry) {
      final dx = _Particles.dx(entry.value.transform!);
      return entry.key > 0 && entry.key < 100 && (dx == 0 || dx == width);
    });
    final atWall = motion.animationDuration.inMicroseconds * bounce.key ~/ 100;
    final step = (atWall ~/ 2).clamp(1, 40000);
    await tester.pump(.new(microseconds: atWall - step));
    final before = x();
    await tester.pump(.new(microseconds: step));
    final edge = x();
    await tester.pump(.new(microseconds: step));
    final after = x();
    expect(edge, closeTo(_Particles.dx(bounce.value.transform!), .001));
    expect((edge - before) * (after - edge), lessThan(0));
    expect(after, closeTo(before, .001));

    await _Particles.setCount(tester, 1000);
    expect(particles, findsNWidgets(1000));
    expect(tester.widget<Div>(first), same(widget));
    expect(tester.renderObject<RenderDiv>(first), same(render));

    final play = _Particles.key('div-particle-playback');
    await tester.tap(play);
    await tester.pump();
    final paused = x();
    await tester.pump(const .new(milliseconds: 100));
    expect(x(), paused);

    await _Particles.setCount(tester, 100);
    expect(particles, findsNWidgets(100));
    expect(x(), paused);
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 32));
    expect(x(), isNot(paused));

    await tester.tap(_Particles.key('back'));
    await tester.pumpAndSettle();
    expect(arena, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('三个模式使用同样的粒子起点，只挂载当前模式的节点', (tester) async {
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
    final nodes = find.descendant(of: arena, matching: find.byType(Div));
    final boxes = find.descendant(of: arena, matching: find.byType(SizedBox));
    final canvas = _Particles.key('div-particle-canvas');
    final painters = find.descendant(of: arena, matching: find.byType(CustomPaint));
    expect(nodes, findsNWidgets(100));
    expect(boxes, findsNothing);
    expect(canvas, findsNothing);
    expect(tester.widget<Button>(divMode).semanticLabel, 'Div（当前模式）');
    expect(tester.getCenter(divMode).dx, greaterThan(tester.getCenter(_Particles.key('back')).dx));
    expect(tester.getCenter(sizedMode).dx, greaterThan(tester.getCenter(divMode).dx));
    expect(tester.getCenter(canvasMode).dx, greaterThan(tester.getCenter(sizedMode).dx));
    final first = _Particles.key('div-particle-0');
    final radius = tester.getSize(first).width / 2;
    final firstBox = tester.renderObject<RenderDiv>(first).committedResolvedStyle.box;
    final matrix = firstBox.transform!.toMatrix4();
    final initialX = matrix.entry(0, 3) + radius;
    final initialY = matrix.entry(1, 3) + radius;

    await tester.tap(sizedMode);
    await tester.pump();
    expect(tester.widget<Button>(sizedMode).semanticLabel, 'SizedBox（当前模式）');
    expect(nodes, findsNothing);
    expect(boxes, findsNWidgets(100));
    expect(painters, findsNWidgets(100));
    expect(canvas, findsNothing);
    final firstSized = _Particles.key('sized-particle-0');
    final box = tester.widget<SizedBox>(firstSized);
    Offset sizedCenter() => tester.getCenter(firstSized) - tester.getTopLeft(arena);
    final sizedStart = sizedCenter();
    expect(sizedStart.dx, closeTo(initialX, .001));
    expect(sizedStart.dy, closeTo(initialY, .001));
    expect(tester.getSize(firstSized).width, closeTo(radius * 2, .001));

    await _Particles.setCount(tester, 1000);
    expect(boxes.evaluate(), hasLength(1000));
    expect(tester.widget<SizedBox>(firstSized), same(box));
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 42));
    expect(sizedCenter(), isNot(sizedStart));
    expect(tester.widget<SizedBox>(firstSized), same(box));
    await tester.tap(play);
    await tester.pump();
    final sizedStopped = sizedCenter();
    await tester.pump(const .new(milliseconds: 120));
    expect(sizedCenter(), sizedStopped);
    await tester.tap(canvasMode);
    await tester.pump();
    expect(tester.widget<Button>(canvasMode).semanticLabel, 'Canvas（当前模式）');
    expect(nodes, findsNothing);
    expect(boxes, findsNothing);
    expect(canvas, findsOneWidget);
    expect(painters, findsOneWidget);
    CustomPainter painter() => tester.widget<CustomPaint>(canvas).painter!;
    _CircleRecorder draw() {
      final recorder = _CircleRecorder();
      painter().paint(recorder, tester.getSize(canvas));
      return recorder;
    }

    final initial = draw().circles;
    expect(initial.length, 1000);
    expect(initial.first.center.dx, closeTo(initialX, .001));
    expect(initial.first.center.dy, closeTo(initialY, .001));
    expect(initial.first.radius, closeTo(radius, .001));
    expect(initial.first.color.toARGB32(), firstBox.bgColor!.toARGB32());

    await _Particles.setCount(tester, 100);
    final reduced = draw().circles;
    expect(reduced.length, 100);
    expect(reduced.first.center, initial.first.center);
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
    final before = painter();
    await tester.pump(const .new(milliseconds: 42));
    expect(painter(), same(before), reason: '单时钟直接重绘，不需重建 Painter');
    expect(draw().circles.first.center, isNot(initial.first.center));

    await tester.tap(play);
    await tester.pump();
    final stopped = draw().circles.first.center;
    await tester.pump(const .new(milliseconds: 150));
    expect(draw().circles.first.center, stopped);
    await tester.tap(divMode);
    await tester.pumpAndSettle();
    expect(tester.widget<Button>(divMode).semanticLabel, 'Div（当前模式）');
    expect(canvas, findsNothing);
    expect(boxes, findsNothing);
    expect(nodes, findsNWidgets(100));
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

  static double dx(Transform transform) => transform.toMatrix4().entry(0, 3);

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

class _CircleRecorder extends TestRecordingCanvas {
  final circles = <({Offset center, double radius, Color color})>[];

  @override
  void drawCircle(Offset center, double radius, Paint paint) {
    circles.add((center: center, radius: radius, color: paint.color));
  }
}
