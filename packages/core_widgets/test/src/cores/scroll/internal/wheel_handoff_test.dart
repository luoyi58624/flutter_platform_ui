import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fixture {
  _Fixture({this.axis = .vertical, this.reverse = false});

  final Axis axis;
  final bool reverse;
  final outer = GlobalKey<ScrollState>();
  final inner = GlobalKey<ScrollState>();

  Widget _extent(double value) => axis == .vertical ? Div(style: .new(height: value)) : Div(style: .new(width: value));

  Future<void> mount(WidgetTester tester, {ScrollBehavior? innerBehavior}) async {
    addTearDown(() async {
      await tester.pumpAndSettle();
      await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
    });
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: ScrollConfiguration(
          behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
          child: Div(
            style: .new(alignment: .center),
            child: SizedBox(
              width: 320,
              height: 400,
              child: KeyedSubtree(
                key: ValueKey('outer'),
                child: Scroll(
                  key: outer,
                  scrollAxis: axis,
                  reverse: reverse,
                  physics: .clamp,
                  children: [
                    SizedBox(child: _extent(60)),
                    SizedBox(
                      child: SizedBox(
                        width: axis == .horizontal ? 200 : null,
                        height: axis == .vertical ? 200 : null,
                        child: KeyedSubtree(
                          key: ValueKey('inner'),
                          child: Scroll(
                            key: inner,
                            scrollBehavior: innerBehavior,
                            scrollAxis: axis,
                            reverse: reverse,
                            physics: .clamp,
                            children: [SizedBox(child: _extent(1000))],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(child: _extent(1000)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Offset innerPoint(WidgetTester tester) =>
      tester.getRect(find.byKey(ValueKey('inner'))).intersect(tester.getRect(find.byKey(ValueKey('outer')))).center;

  Offset outerPoint(WidgetTester tester) {
    final rect = tester.getRect(find.byKey(ValueKey('outer')));
    if (axis == .vertical) return .new(rect.center.dx, reverse ? rect.bottom - 10 : rect.top + 10);
    return .new(reverse ? rect.right - 10 : rect.left + 10, rect.center.dy);
  }

  Future<void> wheel(WidgetTester tester, Offset point, {int firstFrameMs = 0, int settleMs = 240}) async {
    final delta = reverse ? -80.0 : 80.0;
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: point,
        kind: .mouse,
        scrollDelta: axis == .vertical ? .new(0, delta) : .new(delta, 0),
        timeStamp: .new(microseconds: tester.binding.clock.now().microsecondsSinceEpoch),
      ),
    );
    await tester.pump(.new(milliseconds: firstFrameMs));
    if (settleMs > 0) await tester.pump(.new(milliseconds: settleMs));
  }
}

void main() {
  for (final axis in Axis.values) {
    for (final reverse in [false, true]) {
      for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
        final label = '${axis.name} reverse=$reverse ${platform.name}';
        final variant = TargetPlatformVariant.only(platform);
        _Fixture fixture() => .new(axis: axis, reverse: reverse);

        testWidgets('$label 内层到边界仍接住连续滚轮，停满 500ms 才交给外层', (tester) async {
          final page = fixture();
          await page.mount(tester);
          final end = page.inner.currentState!.maxScrollExtent;
          page.inner.currentState!.jumpTo(end - 20);
          await tester.pump();
          final point = page.innerPoint(tester);

          await page.wheel(tester, point);
          expect(page.inner.currentState!.offset, closeTo(end, .01));
          expect(page.outer.currentState!.offset, 0, reason: '同一格滚轮的剩余量不能溢出到外层');
          for (var i = 0; i < 3; i++) {
            await tester.pump(.new(milliseconds: 259));
            await page.wheel(tester, point);
            expect(page.outer.currentState!.offset, 0, reason: '499ms 时边界空消费仍续期');
          }

          await tester.pump(.new(milliseconds: 260));
          await page.wheel(tester, point);
          expect(page.inner.currentState!.offset, closeTo(end, .01));
          expect(page.outer.currentState!.offset, closeTo(80, .01));
          await tester.pumpAndSettle();
        }, variant: variant);

        testWidgets('$label 鼠标移出内层后立即交接', (tester) async {
          final page = fixture();
          await page.mount(tester);
          await page.wheel(tester, page.innerPoint(tester));
          final innerOffset = page.inner.currentState!.offset;
          final rect = tester.getRect(find.byKey(ValueKey('inner')));
          final outside = axis == .vertical
              ? Offset(rect.center.dx, rect.top - 2)
              : Offset(rect.left - 2, rect.center.dy);
          await page.wheel(tester, outside);
          expect(page.outer.currentState!.offset, closeTo(80, .01));
          expect(page.inner.currentState!.offset, closeTo(innerOffset, .01));
          await tester.pumpAndSettle();
        }, variant: variant);

        testWidgets('$label 外层连续滚动经过内层不换目标，停顿后才重新命中', (tester) async {
          final page = fixture();
          await page.mount(tester);
          await page.wheel(tester, page.outerPoint(tester));
          await tester.pump(.new(milliseconds: 259));
          await page.wheel(tester, page.innerPoint(tester));
          expect(page.outer.currentState!.offset, closeTo(160, .01));
          expect(page.inner.currentState!.offset, 0);

          await tester.pump(.new(milliseconds: 260));
          await page.wheel(tester, page.innerPoint(tester));
          expect(page.outer.currentState!.offset, closeTo(160, .01));
          expect(page.inner.currentState!.offset, closeTo(80, .01));
          await tester.pumpAndSettle();
        }, variant: variant);
      }
    }
  }

  testWidgets('接收者锁在首帧延迟时照常到期，交接会停止旧接收者的动画', (tester) async {
    final page = _Fixture();
    await page.mount(tester);
    // 首帧到来前就经过 500ms，动画开始时滚轮接收者锁已经到期。
    await page.wheel(tester, page.outerPoint(tester), firstFrameMs: 501, settleMs: 16);
    final outerOffset = page.outer.currentState!.offset;
    expect(outerOffset, inExclusiveRange(0, 80));

    await page.wheel(tester, page.innerPoint(tester));
    await tester.pumpAndSettle();
    expect(page.outer.currentState!.offset, closeTo(outerOffset, .01));
    expect(page.inner.currentState!.offset, closeTo(80, .01));
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('内层起始已贴边且没有接收者锁时，首格直接由外层接收', (tester) async {
    final page = _Fixture();
    await page.mount(tester);
    page.inner.currentState!.jumpTo(page.inner.currentState!.maxScrollExtent);
    await tester.pump();
    await page.wheel(tester, page.innerPoint(tester));
    expect(page.outer.currentState!.offset, 80);
  });

  testWidgets('内层列表自定义滚轮换轴键，外层仍沿用环境配置', (tester) async {
    final page = _Fixture();
    await page.mount(tester, innerBehavior: const ScrollBehavior().copyWith(pointerAxisModifiers: {.controlLeft}));
    await tester.sendKeyDownEvent(.controlLeft);
    await page.wheel(tester, page.innerPoint(tester));
    await tester.sendKeyUpEvent(.controlLeft);
    expect(page.inner.currentState!.offset, 0);
    expect(page.outer.currentState!.offset, closeTo(80, .01));
  });

  testWidgets('Shift 加纵向滚轮保留官方横向滚动规则', (tester) async {
    final page = _Fixture(axis: .horizontal);
    await page.mount(tester);
    await tester.sendKeyDownEvent(.shiftLeft);
    await tester.sendEventToBinding(PointerScrollEvent(position: page.innerPoint(tester), scrollDelta: .new(0, 80)));
    await tester.pump();
    await tester.sendKeyUpEvent(.shiftLeft);
    await tester.pumpAndSettle();
    expect(page.inner.currentState!.offset, 80);
    expect(page.outer.currentState!.offset, 0);
  });
}
