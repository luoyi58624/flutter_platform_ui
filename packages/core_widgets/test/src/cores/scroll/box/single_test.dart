import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show VirtualViewport;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final viewport = find.byType(VirtualViewport);
  const key = ValueKey('body');
  final body = find.byKey(key);

  Widget host(Widget child, {TextDirection direction = .ltr}) => Directionality(
    textDirection: direction,
    child: ScrollConfiguration(
      behavior: const ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
      child: Div(
        style: const .new(alignment: .topLeft),
        child: child,
      ),
    ),
  );

  late GlobalKey<ScrollState> controller;
  setUp(() => controller = GlobalKey<ScrollState>());

  for (final axis in Axis.values) {
    testWidgets('宽松约束下按正文与内边距收缩，干布局与固有尺寸一致：${axis.name}', (tester) async {
      await tester.pumpWidget(
        host(
          Scroll(
            key: controller,
            scrollAxis: axis,

            children: [
              Padding(
                padding: const .fromLTRB(3, 5, 7, 9),
                child: const SizedBox(key: key, width: 80, height: 40),
              ),
            ],
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(viewport);
      expect(box.size, const Size(90, 54));
      expect(tester.getTopLeft(body), const Offset(3, 5));
      expect(box.getDryLayout(const .new(maxWidth: 200, maxHeight: 100)), box.size);
      expect(box.getMinIntrinsicWidth(100), 90);
      expect(box.getMaxIntrinsicWidth(100), 90);
      expect(box.getMinIntrinsicHeight(200), 54);
      expect(box.getMaxIntrinsicHeight(200), 54);
      expect(controller.currentState!.maxScrollExtent, 0);
      expect(controller.currentState!.widget.semanticChildCount, isNull);
      expect(find.byType(IndexedSemantics), findsNothing);
    });

    for (final reverse in [false, true]) {
      testWidgets('紧约束保留交叉轴，滚动位移与反向起点一致：${axis.name} reverse=$reverse', (tester) async {
        final vertical = axis == .vertical;
        await tester.pumpWidget(
          host(
            SizedBox(
              width: 120,
              height: 100,
              child: Scroll(
                key: controller,
                scrollAxis: axis,
                reverse: reverse,
                children: [const SizedBox(key: key, width: 420, height: 400)],
              ),
            ),
          ),
        );
        expect(tester.getSize(body), vertical ? const Size(120, 400) : const Size(420, 100));
        expect(controller.currentState!.maxScrollExtent, 300);
        Offset origin(double pixels) {
          final delta = reverse ? pixels - 300 : -pixels;
          return vertical ? .new(0, delta) : .new(delta, 0);
        }

        expect(tester.getTopLeft(body), origin(0));
        controller.currentState!.jumpTo(80);
        await tester.pump();
        expect(tester.getTopLeft(body), origin(80));
      });
    }
  }

  testWidgets('弹窗只限制最大尺寸，长正文保持自然宽度且可拖动', (tester) async {
    await tester.pumpWidget(
      host(
        Div(
          style: const .new(maxWidth: 240, maxHeight: 180),
          child: Scroll(
            key: controller,

            children: [
              Padding(
                padding: const .all(10),
                child: const SizedBox(key: key, width: 120, height: 500),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(viewport), const Size(140, 180));
    expect(controller.currentState!.maxScrollExtent, 340);
    await tester.drag(viewport, const .new(0, -90));
    await tester.pumpAndSettle();
    expect(controller.currentState!.offset, greaterThan(0));
    expect(tester.getTopLeft(body).dy, closeTo(10 - controller.currentState!.offset, .01));
  });

  testWidgets('主轴无界时按正文收缩，空正文不保留旧尺寸', (tester) async {
    Widget page(Widget? child) => host(
      Column(
        mainAxisSize: .min,
        children: [
          Scroll(key: controller, children: [child ?? const SizedBox.shrink()]),
        ],
      ),
    );
    await tester.pumpWidget(page(const SizedBox(width: 125, height: 85)));
    expect(tester.getSize(viewport), const Size(125, 85));
    await tester.pumpWidget(page(null));
    expect(tester.getSize(viewport), Size.zero);
    expect(controller.currentState!.maxScrollExtent, 0);
  });

  testWidgets('RTL 水平方向从右侧起滚，方向性内边距随正文滚动', (tester) async {
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 100,
          child: Scroll(
            key: controller,
            scrollAxis: .horizontal,

            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                child: const SizedBox(key: key, width: 200, height: 30),
              ),
            ],
          ),
        ),
        direction: .rtl,
      ),
    );
    expect(controller.currentState!.maxScrollExtent, 120);
    expect(tester.getTopRight(body).dx, 88);
    controller.currentState!.jumpTo(120);
    await tester.pump();
    expect(tester.getTopLeft(body).dx, 8);
  });

  testWidgets('ensureVisible 后能点击原来在视口外的目标，正文缩短或清空时修正偏移', (tester) async {
    var taps = 0;
    Widget page(Widget? child) => host(
      SizedBox(
        width: 160,
        height: 100,
        child: Scroll(key: controller, children: [child ?? const SizedBox.shrink()]),
      ),
    );
    await tester.pumpWidget(
      page(
        Column(
          children: [
            const SizedBox(height: 250),
            Div(
              key: key,
              style: const .new(width: 100, height: 40, bgColor: .new(0xff000000)),
              event: .new(onTap: (_) => taps++),
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
    await Scroll.reveal(tester.element(body));
    await tester.pumpAndSettle();
    expect(controller.currentState!.offset, 250);
    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.pumpWidget(page(const SizedBox(height: 150)));
    expect(controller.currentState!.offset, 50);
    await tester.pumpWidget(page(null));
    expect(controller.currentState!.offset, 0);
    expect(controller.currentState!.maxScrollExtent, 0);
  });

  testWidgets('回弹视口显露首尾项：先约束目的地，再插值，已在边界时不启动动画', (tester) async {
    const last = ValueKey('last');
    await tester.pumpWidget(
      host(
        SizedBox(
          height: 100,
          child: Scroll(
            physics: .bounce,
            key: controller,
            children: [
              const Column(
                children: [
                  SizedBox(key: key, height: 20),
                  SizedBox(height: 260),
                  SizedBox(key: last, height: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final p = controller.currentState!;
    const duration = Duration(milliseconds: 160);
    final first = tester.element(body);
    p.ensureVisible(first, alignment: .5, duration: duration);
    expect(p.isScrolling.value, isFalse);
    final future = Scroll.reveal(
      tester.element(find.byKey(last)),
      alignment: .5,
      duration: duration,
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const .new(milliseconds: 80));
    expect(p.offset, 100);
    await tester.pump(const .new(milliseconds: 80));
    await future;
    expect(p.offset, 200);
    expect(p.isScrolling.value, isFalse);
    final back = p.ensureVisible(first, alignment: .5, duration: duration, curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 80));
    expect(p.offset, 100);
    await tester.pump(const .new(milliseconds: 80));
    await back;
    expect(p.offset, 0);
    expect(p.isScrolling.value, isFalse);
  });

  testWidgets('程序定位途中可滚范围缩小时立即约束偏移，后续帧不能再越界', (tester) async {
    Widget page(double height) => host(
      SizedBox(
        height: 100,
        child: Scroll(
          physics: .bounce,
          key: controller,
          children: [SizedBox(height: height)],
        ),
      ),
    );
    await tester.pumpWidget(page(500));
    final done = controller.currentState!.animateTo(400, duration: const .new(milliseconds: 160), curve: Curves.linear);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 80));
    expect(controller.currentState!.offset, 200);
    await tester.pumpWidget(page(140));
    expect(controller.currentState!.offset, 40);
    await tester.pump(const .new(milliseconds: 80));
    await done;
    expect(controller.currentState!.offset, 40);
    expect(controller.currentState!.isScrolling.value, isFalse);
  });

  testWidgets('Android 悬浮刷新器回拉可取消，达标松手才刷新且正文不让位', (tester) async {
    var calls = 0;
    final task = Completer<void>();
    await tester.pumpWidget(
      host(
        Scroll(
          refresher: AndroidRefresher(),
          onRefresh: () {
            calls++;
            return task.future;
          },
          children: [const SizedBox(key: key, width: 160, height: 200)],
        ),
      ),
    );
    final ring = find.descendant(of: viewport, matching: find.byType(Progress));
    final canceled = await tester.startGesture(tester.getCenter(body));
    await canceled.moveBy(const .new(0, 160));
    await tester.pump();
    expect(ring, findsOneWidget);
    await canceled.moveBy(const .new(0, -90));
    await canceled.up();
    await tester.pumpAndSettle();
    expect(ring, findsNothing);
    expect(calls, 0);

    final gesture = await tester.startGesture(tester.getCenter(body));
    await gesture.moveBy(const .new(0, 160));
    await tester.pump();
    expect(tester.widget<Progress>(ring).value, isNotNull);
    expect(calls, 0);
    expect(tester.getTopLeft(body).dy, 0);
    await gesture.up();
    await tester.pump();
    await tester.pump(const .new(seconds: 1));
    expect(calls, 1);
    expect(tester.getTopLeft(body).dy, 0);
    expect(tester.widget<Progress>(ring).value, isNull);
    task.complete();
    await tester.pumpAndSettle();
    expect(ring, findsNothing);
    expect(calls, 1);
  });

  testWidgets('iOS 单正文刷新独立占位，收起后恢复滚动范围', (tester) async {
    final refresh = IosRefresher();
    final task = Completer<void>();
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 160,
          height: 100,
          child: Scroll(
            key: controller,
            onRefresh: () => task.future,
            refresher: refresh,
            children: [const SizedBox(key: key, height: 300)],
          ),
        ),
      ),
    );
    final result = refresh.show();
    await tester.pump();
    await tester.pump(const .new(seconds: 1));
    expect(tester.getTopLeft(body).dy, closeTo(refresh.refreshingExtent, .01));
    expect(controller.currentState!.maxScrollExtent, closeTo(200 + refresh.refreshingExtent, .01));
    task.complete();
    await tester.pumpAndSettle();
    await result;
    expect(tester.getTopLeft(body).dy, 0);
    expect(controller.currentState!.maxScrollExtent, closeTo(200, .01));
  });
}
