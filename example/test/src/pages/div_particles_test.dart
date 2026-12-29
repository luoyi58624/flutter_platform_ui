import 'package:core_widgets/base_widgets.dart' show Slider;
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

  testWidgets('右上角开关对照同一组粒子，Canvas 不挂载粒子 Div 且可调数量和暂停', (tester) async {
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

    final toggle = _Particles.key('div-particle-renderer');
    final play = _Particles.key('div-particle-playback');
    final arena = _Particles.key('div-particle-field');
    final nodes = find.descendant(of: arena, matching: find.byType(Div));
    final canvas = find.descendant(of: arena, matching: find.byType(CustomPaint));
    expect(nodes, findsNWidgets(100));
    expect(canvas, findsNothing);
    expect(tester.getCenter(toggle).dx, greaterThan(tester.getCenter(_Particles.key('back')).dx));
    final first = _Particles.key('div-particle-0');
    final radius = tester.getSize(first).width / 2;
    final firstBox = tester.renderObject<RenderDiv>(first).committedResolvedStyle.box;
    final matrix = firstBox.transform!.toMatrix4();
    final initialX = matrix.entry(0, 3) + radius;
    final initialY = matrix.entry(1, 3) + radius;

    await tester.tap(toggle);
    await tester.pump();
    expect(nodes, findsNothing);
    expect(canvas, findsOneWidget);
    CustomPainter painter() => tester.widget<CustomPaint>(canvas).painter!;
    _CircleRecorder draw() {
      final recorder = _CircleRecorder();
      painter().paint(recorder, tester.getSize(canvas));
      return recorder;
    }

    final initial = draw().circles;
    expect(initial, hasLength(100));
    expect(initial.first.center.dx, closeTo(initialX, .001));
    expect(initial.first.center.dy, closeTo(initialY, .001));
    expect(initial.first.radius, closeTo(radius, .001));
    expect(initial.first.color.toARGB32(), firstBox.bgColor!.toARGB32());

    await _Particles.setCount(tester, 1000);
    expect(draw().circles, hasLength(1000));
    expect(draw().circles.first.center, initial.first.center);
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
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(canvas, findsNothing);
    expect(nodes, findsNWidgets(1000));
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
