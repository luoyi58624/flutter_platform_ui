import 'package:base_ui/base_ui.dart' show ElPopupTransition, ElPopup, ElPopupState;
import 'package:base_ui/src/components/feedback/context_menu/mobile.dart' show MobileContextMenuTransition;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _Probe extends ElPopupTransition {
  const _Probe(this.onBuild, {this.onContent}) : super(duration: const Duration(milliseconds: 200));

  final void Function(BuildContext, Animation<double>) onBuild;
  final void Function(BuildContext, Animation<double>)? onContent;

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    onBuild(context, animation);
    return child;
  }

  @override
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) {
    onContent?.call(context, animation);
    return child;
  }
}

void main() {
  const panel = ValueKey('panel');
  const trigger = SizedBox(width: 40, height: 32);
  const box = SizedBox(key: panel, width: 180, height: 100);
  final finder = find.byKey(panel);

  Future<ElPopupState> open(WidgetTester tester, ElPopupTransition transition) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Stack(
          children: [
            Positioned(
              top: 530,
              left: 350,
              child: ElPopup(key: key, transition: transition, builder: (_) => box, child: trigger),
            ),
          ],
        ),
      ),
    );
    key.currentState!.open();
    await tester.pump();
    return key.currentState!;
  }

  testWidgets('自定义过渡通过 context 读取弹窗和翻转后的定位', (tester) async {
    ElPopupState? owner;
    AxisDirection? direction;
    final popup = await open(
      tester,
      _Probe((context, animation) {
        owner = ElPopup.of(context);
        direction = ElPopup.watch(context)?.geometry?.direction;
      }),
    );
    expect(ElPopup.of(tester.element(finder)).position, isNull);
    expect(owner, same(popup));
    expect(direction, AxisDirection.up);
  });

  testWidgets('外壳在两层过渡之间，动画逐帧更新但不重建外壳和正文', (tester) async {
    final key = GlobalKey<ElPopupState>();
    var shells = 0;
    var contents = 0;
    Animation<double>? outer;
    double? progress;
    await tester.pumpWidget(
      ElTestApp(
        home: ElPopup(
          key: key,
          transition: _Probe(
            (context, animation) {
              expect(ElPopup.of(context), same(key.currentState));
              expect(Directionality.of(context), TextDirection.ltr);
              outer = animation;
            },
            onContent: (context, animation) {
              expect(Directionality.of(context), TextDirection.rtl);
              expect(animation, same(outer));
              progress = animation.value;
            },
          ),
          popupBuilder: (context, child) {
            expect(ElPopup.of(context), same(key.currentState));
            shells++;
            return Directionality(textDirection: .rtl, child: child);
          },
          builder: (context) {
            expect(Directionality.of(context), TextDirection.rtl);
            contents++;
            return box;
          },
          child: trigger,
        ),
      ),
    );
    expect((shells, contents), (0, 0));
    key.currentState!.open();
    await tester.pump();
    expect(progress, 0);
    final builds = (shells, contents);
    await tester.pump(const Duration(milliseconds: 100));
    expect(progress, .5);
    expect((shells, contents), builds);
    await tester.pumpAndSettle();
    expect(progress, 1);
  });

  testWidgets('指针换位置时两层共用 State，退场与进场进度独立', (tester) async {
    final key = GlobalKey<ElPopupState>();
    final frames = <Animation<double>>{};
    final contentFrames = <Offset, double>{};
    await tester.pumpWidget(
      ElTestApp(
        home: ElPopup.pointer(
          key: key,
          transition: _Probe(
            (context, animation) {
              expect(ElPopup.of(context), same(key.currentState));
              final panel = ElPopup.watch(context)!;
              final point = panel.position;
              expect(point, isNotNull);
              if (panel.geometry case final geometry?) {
                expect(geometry.anchorRect, point! & Size.zero);
              }
              frames.add(animation);
            },
            onContent: (context, animation) {
              expect(Directionality.of(context), TextDirection.rtl);
              contentFrames[ElPopup.watch(context)!.position!] = animation.value;
            },
          ),
          popupBuilder: (_, child) => Directionality(textDirection: .rtl, child: child),
          builder: (_) => box,
          child: trigger,
        ),
      ),
    );
    key.currentState!.open(position: const Offset(100, 100));
    await tester.pumpAndSettle();
    final first = frames.single;
    key.currentState!.open(position: const Offset(300, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(finder, findsNWidgets(2));
    final active = key.currentState!;
    expect(active.position, const Offset(300, 300));
    expect(active.geometry!.anchorRect, active.position! & Size.zero);
    expect(active.animation!.value, .25);
    final panels = finder.evaluate().map((element) => ElPopup.watch(element)!);
    expect(panels.map((panel) => panel.position), const [Offset(100, 100), Offset(300, 300)]);
    expect(frames, hasLength(2));
    expect(panels.map((panel) => panel.animation.value), [.75, .25]);
    expect(contentFrames, {const Offset(100, 100): .75, const Offset(300, 300): .25});
    expect(first.value, .75);
    expect(frames.last.value, .25);
    await tester.pumpAndSettle();
    expect(finder, findsOneWidget);
    active.close(immediate: true);
    await tester.pump();
    expect(active.geometry, isNull);
    expect(active.position, isNull);
    expect(active.animation, isNull);
  });

  testWidgets('指针按两轴翻转，缩放固定在靠近触发点的角，原始坐标不含偏移', (tester) async {
    final key = GlobalKey<ElPopupState>();
    const shift = Offset(2, 3);
    await tester.pumpWidget(
      ElTestApp(
        home: ElPopup.pointer(
          key: key,
          offset: shift,
          transition: const MobileContextMenuTransition(),
          builder: (_) => box,
          child: trigger,
        ),
      ),
    );
    for (final (point, origin) in const [
      (Offset(20, 20), Alignment.topLeft),
      (Offset(780, 20), Alignment.topRight),
      (Offset(20, 580), Alignment.bottomLeft),
      (Offset(780, 580), Alignment.bottomRight),
    ]) {
      key.currentState!.open(position: point);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final context = tester.element(finder);
      final geometry = ElPopup.of(context).geometry!;
      expect(ElPopup.of(context).position, point);
      expect(geometry.origin, origin);
      expect(geometry.anchorRect, point & Size.zero);
      final frame = Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
      expect(frame.width, inExclusiveRange(0, 180));
      expect(
        origin.withinRect(frame),
        offsetMoreOrLessEquals(point - Offset(origin.x * shift.dx, origin.y * shift.dy)),
      );
      key.currentState!.close(immediate: true);
      await tester.pump();
    }
  });

  testWidgets('滑入根据实际方向偏移，退场采用独立时长', (tester) async {
    final popup = await open(
      tester,
      const ElPopupTransition.slide(
        distance: 20,
        curve: Curves.linear,
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 60),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getBottomRight(finder).dy, 540);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getBottomRight(finder).dy, 530);
    popup.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 61));
    expect(finder, findsNothing);
  });

  testWidgets('展开过渡只改变主轴，翻转后保持靠近目标的一边固定', (tester) async {
    await open(tester, const ElPopupTransition.expand(begin: .2));
    final rect = Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
    expect(rect.width, closeTo(180, .001));
    expect(rect.height, closeTo(20, .001));
    expect(rect.bottom, 530);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(finder) - tester.getTopLeft(finder), const Offset(180, 100));
  });

  testWidgets('等比缩放中途关闭停在当前尺寸，退场只改变透明度', (tester) async {
    final popup = await open(tester, const MobileContextMenuTransition());
    Rect frame() => Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
    await tester.pump(const Duration(milliseconds: 150));
    final mid = frame();
    expect(mid.width, inExclusiveRange(0, 180));
    expect(mid.width / mid.height, closeTo(1.8, .001));
    popup.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(frame(), mid);
    await tester.pumpAndSettle();
    expect(finder, findsNothing);
  });

  testWidgets('连接过渡按面板占屏比例调速，减弱动态效果时仅淡入淡出', (tester) async {
    for (final reduced in [false, true]) {
      final key = GlobalKey<ElPopupState>();
      await tester.pumpWidget(
        ElTestApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(800, 600), disableAnimations: reduced),
            child: Center(
              child: ElPopup(
                key: key,
                transition: const .connected(),
                builder: (_) => const SizedBox(key: panel, width: 400, height: 240),
                child: trigger,
              ),
            ),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pump();
      Rect frame() => Rect.fromPoints(tester.getTopLeft(finder), tester.getBottomRight(finder));
      final opacity = find.ancestor(of: finder, matching: find.byType(Opacity)).first;
      expect(frame().size, reduced ? const Size(400, 240) : const Size(40, 32));
      // 覆盖 20% 视口，时长达到 1.5 倍上限。
      final base = Duration(milliseconds: reduced ? 125 : 225);
      await tester.pump(base);
      expect(tester.widget<Opacity>(opacity).opacity, closeTo(const Cubic(0, 0, .2, 1).transform(2 / 3), .002));
      await tester.pump(base ~/ 2);
      expect(tester.widget<Opacity>(opacity).opacity, 1);
      expect(frame().size, const Size(400, 240));
      key.currentState!.close();
      await tester.pump();
      await tester.pump(Duration(milliseconds: reduced ? 125 : 185));
      expect(finder, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 4));
      expect(finder, findsNothing);
    }
  });
}
