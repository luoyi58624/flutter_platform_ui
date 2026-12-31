import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Positioned;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/pages/home.dart';
import 'package:example/src/pages/pelican_bike/index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('窄屏从目录进入，车轮和踩踏响应调速、暂停、场景切换及复位', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const .new(0xffffffff),
        home: HomePage(onOpenTestPage: () {}),
        routes: {'/pelican-bike': (_) => const PelicanBikePage()},
        pageRouteBuilder: _RideFind.route,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_RideFind.label('鹈鹕骑车'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 180));
    expect(find.byType(PelicanBikePage), findsOneWidget);
    expect(_RideFind.label('骑行中'), findsOneWidget);

    final wheelBefore = _RideFind.angle(tester);
    final footBefore = _RideFind.footLeft(tester);
    const sample = Duration(milliseconds: 40);
    await tester.pump(sample);
    final deltaAtCruise = _RideFind.delta(wheelBefore, _RideFind.angle(tester));
    expect(deltaAtCruise, greaterThan(0));
    expect(_RideFind.footLeft(tester), isNot(footBefore));

    final playback = _RideFind.key('pelican-play');
    await tester.ensureVisible(playback);
    await tester.pump();
    await tester.tap(playback);
    await tester.pump();
    expect(_RideFind.label('已暂停'), findsOneWidget);
    final parked = _RideFind.angle(tester);
    final parkedFoot = _RideFind.footLeft(tester);
    await tester.pump(const .new(milliseconds: 480));
    expect(_RideFind.angle(tester), parked);
    expect(_RideFind.footLeft(tester), parkedFoot);

    final speed = _RideFind.key('pelican-speed');
    await tester.ensureVisible(speed);
    await tester.pump();
    final track = tester.getRect(speed);
    await tester.tapAt(.new(track.right - 3, track.center.dy));
    await tester.pumpAndSettle();
    expect(_RideFind.label('2.0×'), findsOneWidget);

    final night = _RideFind.key('pelican-night');
    await tester.ensureVisible(night);
    await tester.pump();
    await tester.tap(night);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(_RideFind.key('pelican-scene')).semantics?.properties.label, '夜色海岸上的骑车鹈鹕');
    expect(_RideFind.angle(tester), parked);
    expect(_RideFind.footLeft(tester), parkedFoot);
    expect(_RideFind.label('2.0×'), findsOneWidget);

    await tester.ensureVisible(playback);
    await tester.pump();
    await tester.tap(playback);
    await tester.pump();
    expect(_RideFind.label('踏频 132 RPM'), findsOneWidget);
    final resumedAt = _RideFind.angle(tester);
    expect(resumedAt, parked);
    await tester.pump(sample);
    expect(_RideFind.delta(resumedAt, _RideFind.angle(tester)), closeTo(2 * deltaAtCruise, .001));

    await tester.tap(playback);
    await tester.pump();
    await tester.tap(_RideFind.key('pelican-reset'));
    await tester.pump();
    expect(_RideFind.angle(tester), 0);
    expect(_RideFind.label('已暂停'), findsOneWidget);

    final day = _RideFind.key('pelican-day');
    await tester.ensureVisible(day);
    await tester.pump();
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(_RideFind.key('pelican-scene')).semantics?.properties.label, '白昼海岸上的骑车鹈鹕');
    final back = _RideFind.key('back');
    await tester.ensureVisible(back);
    await tester.pump();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(PelicanBikePage), findsNothing);
    expect(_RideFind.label('鹈鹕骑车'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面布局尊重减少动态效果，仍可主动播放', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(1240, 720);
    addTearDown(tester.view.reset);
    final app = WidgetsApp(
      color: const .new(0xffffffff),
      home: const PelicanBikePage(),
      pageRouteBuilder: _RideFind.route,
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
    );
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(_RideFind.label('已暂停'), findsOneWidget);
    expect(_RideFind.angle(tester), 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(app);

    await tester.tap(_RideFind.key('pelican-play'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 40));
    expect(_RideFind.label('骑行中'), findsOneWidget);
    expect(_RideFind.angle(tester), isNot(0));
    expect(tester.takeException(), isNull);
  });
}

abstract final class _RideFind {
  static PageRoute<T> route<T>(RouteSettings settings, WidgetBuilder builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
    transitionDuration: .zero,
    reverseTransitionDuration: .zero,
  );

  static Finder label(String text) => find.byWidgetPredicate((widget) => widget is Div && widget.child == text);

  static Finder key(String name) => find.byKey(.new(name));

  static double angle(WidgetTester tester) {
    final matrix = tester.widget<Div>(key('pelican-rear-wheel')).style!.transform!.toMatrix4();
    return math.atan2(matrix.entry(1, 0), matrix.entry(0, 0));
  }

  static double delta(double a, double b) => (b - a) % (2 * math.pi);

  static Object? footLeft(WidgetTester tester) => tester.widget<Positioned>(key('pelican-foot')).left;
}
