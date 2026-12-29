import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();

  Widget host(Widget child, {TextDirection direction = .ltr}) => EventEngin.root(
    child: Directionality(
      textDirection: direction,
      child: Center(child: SizedBox(width: 300, height: 500, child: child)),
    ),
  );

  for (final (axis, skip) in <(Axis?, bool)>[
    (.vertical, false),
    (null, false),
    (.horizontal, false),
    (.vertical, true),
  ]) {
    testWidgets('内层横拖起手已贴尾，只向允许横拖的祖先接力：父轴 $axis，另有横向祖先 $skip', (tester) async {
      final inner = GlobalKey<ScrollState>(), parent = GlobalKey<ScrollState>(), outer = GlobalKey<ScrollState>();
      final panel = Scroll(
        key: parent,
        scrollAxis: axis,
        overflowX: true,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [
          SizedBox(
            width: 300,
            height: 150,
            child: Scroll(
              key: inner,
              scrollAxis: .horizontal,
              physics: .clamp,
              scrollbar: const NoScrollbar(),
              children: [const SizedBox(width: 900)],
            ),
          ),
          const SizedBox(width: 800, height: 1000),
        ],
      );
      await tester.pumpWidget(
        host(
          skip
              ? Scroll(
                  key: outer,
                  scrollAxis: .horizontal,
                  physics: .clamp,
                  scrollbar: const NoScrollbar(),
                  children: [
                    SizedBox(width: 300, child: panel),
                    const SizedBox(width: 500),
                  ],
                )
              : panel,
        ),
      );
      await inner.currentState!.scrollToEnd();
      await tester.pump();
      expect(inner.currentState!.offset, 600);
      expect(parent.currentState!.dimensionsOf(.horizontal)!.max, isPositive);
      final view = find.byKey(inner);
      final start = tester.getTopLeft(view);
      final finger = await tester.startGesture(tester.getCenter(view));
      await finger.moveBy(const .new(-20, 0));
      await finger.moveBy(const .new(-70, 0));
      await finger.cancel();
      await tester.pump();

      expect(inner.currentState!.offset, 600);
      final moved = start.dx - tester.getTopLeft(view).dx;
      if (axis == .vertical) {
        expect(parent.currentState!.offset2D, Offset.zero);
      } else {
        expect(parent.currentState!.offset2D.dx, isPositive);
      }
      if (skip) expect(outer.currentState!.offset, isPositive);
      expect(moved, (outer.currentState?.offset ?? 0) + parent.currentState!.offset2D.dx);
    });
  }

  for (final (kind, skip) in <(PointerDeviceKind, bool)>[(.touch, false), (.touch, true), (.stylus, false)]) {
    testWidgets('同轴接力按本次设备过滤只允许笔的父层：${kind.name}，另有触摸祖先 $skip', (tester) async {
      final inner = GlobalKey<ScrollState>(), parent = GlobalKey<ScrollState>(), outer = GlobalKey<ScrollState>();
      final pen = const ScrollBehavior().copyWith(dragDevices: {.stylus});
      final panel = Scroll(
        key: parent,
        scrollAxis: .horizontal,
        scrollBehavior: skip ? null : pen,
        physics: .clamp,
        scrollbar: const NoScrollbar(),
        children: [
          SizedBox(
            width: 300,
            child: Scroll(
              key: inner,
              scrollAxis: .horizontal,
              scrollBehavior: const ScrollBehavior().copyWith(dragDevices: {kind}),
              physics: .clamp,
              scrollbar: const NoScrollbar(),
              children: [const SizedBox(width: 900)],
            ),
          ),
          const SizedBox(width: 800),
        ],
      );
      await tester.pumpWidget(
        host(
          skip
              ? Scroll(
                  key: outer,
                  scrollAxis: .horizontal,
                  scrollBehavior: const ScrollBehavior().copyWith(dragDevices: {.touch}),
                  physics: .clamp,
                  scrollbar: const NoScrollbar(),
                  children: [
                    SizedBox(
                      width: 300,
                      child: ScrollConfiguration(behavior: pen, child: panel),
                    ),
                    const SizedBox(width: 800),
                  ],
                )
              : panel,
        ),
      );
      await inner.currentState!.scrollToEnd();
      await tester.pump();
      expect(inner.currentState!.offset, 600);
      expect(parent.currentState!.maxScrollExtent, 800);
      final point = tester.getCenter(find.byKey(inner));
      final drag = await tester.startGesture(point, kind: kind);
      await drag.moveBy(const .new(-20, 0));
      await drag.moveBy(const .new(-70, 0));
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(inner.currentState!.offset, 600);
      expect(parent.currentState!.offset, kind == .stylus ? isPositive : 0);
      if (skip) expect(outer.currentState!.offset, isPositive);

      if (kind == .touch && !skip) {
        await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: const .new(40, 0)));
        await tester.pumpAndSettle();
        expect(parent.currentState!.offset, 40, reason: '拖动设备白名单不限制滚轮');
      }
    });
  }

  for (final (axis, direction) in <(Axis, TextDirection)>[(.vertical, .ltr), (.vertical, .rtl), (.horizontal, .ltr)]) {
    testWidgets('副轴按 builder 留白内的真实窗口最短显露：$axis $direction', (tester) async {
      final key = GlobalKey<ScrollState>(), target = GlobalKey();
      final x = axis == .vertical;
      late ScrollState inside;
      await tester.pumpWidget(
        host(
          Scroll(
            key: key,
            scrollAxis: axis,
            overflowX: x,
            overflowY: !x,
            physics: .clamp,
            scrollbar: const NoScrollbar(),
            builder: (context, viewport) {
              inside = Scroll.of(context);
              return Padding(
                padding: x ? const .symmetric(horizontal: 10) : const .symmetric(vertical: 10),
                child: viewport,
              );
            },
            children: [
              Padding(
                padding: x ? const .directional(start: 400, end: 50) : const .only(top: 600, bottom: 50),
                child: SizedBox(key: target, width: 50, height: 50),
              ),
            ],
          ),
          direction: direction,
        ),
      );
      final state = key.currentState!;
      expect(inside, same(state));
      expect(state.dimensionsOf(x ? .horizontal : .vertical)!.viewport, x ? 280 : 480);
      final frame = tester.getRect(find.byKey(key));
      final item = find.byKey(target);
      void checkEdge() {
        final rect = tester.getRect(item);
        expect(state.offset2D, x ? const Offset(170, 0) : const Offset(0, 170));
        if (!x) {
          expect(rect.bottom, frame.bottom - 10);
        } else if (direction == .rtl) {
          expect(rect.left, frame.left + 10);
        } else {
          expect(rect.right, frame.right - 10);
        }
      }

      await state.ensureVisible(target.currentContext!);
      await tester.pump();
      checkEdge();
      await state.scrollTo(x: 0, y: 0);
      await tester.pump();
      await Scroll.reveal(target.currentContext!, alignment: 1);
      await tester.pump();
      checkEdge();

      // 留白固定不平移，但仍在宿主的滚轮命中范围内。
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: frame.topLeft + const .new(5, 5),
          scrollDelta: !x
              ? const .new(0, -40)
              : direction == .rtl
              ? const .new(40, 0)
              : const .new(-40, 0),
        ),
      );
      await tester.pumpAndSettle();
      expect(state.offset2D, x ? const Offset(130, 0) : const Offset(0, 130));
    });
  }

  testWidgets('嵌套显露逐层计算，固定侧栏不是本层正文的定位目标', (tester) async {
    final inner = GlobalKey<ScrollState>(), outer = GlobalKey<ScrollState>();
    final fixed = GlobalKey(), target = GlobalKey();
    await tester.pumpWidget(
      host(
        Scroll(
          key: outer,
          scrollbar: const NoScrollbar(),
          children: [
            const SizedBox(height: 600),
            SizedBox(
              height: 200,
              child: Scroll(
                key: inner,
                overflowX: true,
                scrollbar: const NoScrollbar(),
                builder: (_, viewport) => Row(
                  crossAxisAlignment: .start,
                  children: [
                    SizedBox(key: fixed, width: 20, height: 100),
                    Expanded(child: viewport),
                  ],
                ),
                children: [
                  Padding(
                    padding: const .only(left: 400, right: 50),
                    child: SizedBox(key: target, width: 50, height: 50),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await Scroll.reveal(target.currentContext!, alignment: 1);
    await tester.pumpAndSettle();
    expect(inner.currentState!.offset2D, const Offset(170, 0));
    expect(outer.currentState!.offset, 150);
    expect(tester.getBottomRight(find.byKey(target)), tester.getBottomRight(find.byKey(outer)));
    await inner.currentState!.ensureVisible(fixed.currentContext!, alignment: 1);
    await tester.pumpAndSettle();
    expect(inner.currentState!.offset2D, const Offset(170, 0));
  });
}
