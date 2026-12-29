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
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
          transitionDuration: .zero,
          reverseTransitionDuration: .zero,
        ),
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

    final slider = _Particles.key('div-particle-count');
    final track = tester.getRect(slider);
    await tester.tapAt(.new(track.right - 3, track.center.dy));
    await tester.pump();
    expect(particles, findsNWidgets(1000));
    expect(tester.widget<Div>(first), same(widget));
    expect(tester.renderObject<RenderDiv>(first), same(render));

    final play = _Particles.key('div-particle-playback');
    await tester.tap(play);
    await tester.pump();
    final paused = x();
    await tester.pump(const .new(milliseconds: 100));
    expect(x(), paused);

    await tester.tapAt(.new(track.left + 3, track.center.dy));
    await tester.pump();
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
}

abstract final class _Particles {
  static Finder key(String name) => find.byKey(.new(name));

  static double dx(Transform transform) => transform.toMatrix4().entry(0, 3);
}
