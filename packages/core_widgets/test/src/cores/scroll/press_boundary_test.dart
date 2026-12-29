import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState, EventEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart' show Stack;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const point = Offset(200, 200);
  const tint = Style(bgColor: .new(0xff336699));
  const tile = Style(height: 6000, onTap: tint);
  const frame = ValueKey('frame');

  Future<void> mount(WidgetTester tester, Widget child) => tester.pumpWidget(
    Directionality(
      textDirection: .ltr,
      child: RepaintBoundary(key: frame, child: child),
    ),
  );

  Future<TestGesture> catchTail(WidgetTester tester, {bool nested = false}) async {
    if (nested) {
      await tester.flingFrom(point, const .new(-120, 0), 2000);
      await tester.pump();
    }
    await tester.flingFrom(const .new(600, 200), const .new(0, -120), 2000);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 620));
    return tester.startGesture(point);
  }

  testWidgets('主滚动区不能提前认领正文暂存的焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await mount(
      tester,
      Scroll(
        primary: true,
        children: [Div(style: tile, focusNode: focus)],
      ),
    );
    final finger = await catchTail(tester);
    await finger.up();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets('副轴续接回弹不撤销主轴轻点', (tester) async {
    var taps = 0;
    final key = GlobalKey<ScrollState>();
    await mount(
      tester,
      Scroll(
        key: key,
        scrollAxis: null,
        physics: .bounce,
        children: [
          Div(
            style: const .new(width: 6000, height: 6000),
            event: .new(onTap: (_) => taps++),
          ),
        ],
      ),
    );
    await tester.flingFrom(point, const .new(120, -120), 600);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 520));
    expect(key.currentState!.offset2D.dx, inExclusiveRange(-2, 0));
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(key.currentState!.offset2D.dx, 0);
  });

  for (final overlay in [false, true]) {
    testWidgets('尾段超时只取消正文，不取消${overlay ? "透明兄弟" : "固定外壳"}', (tester) async {
      final taps = <String>[];
      await mount(
        tester,
        Scroll(
          builder: (_, viewport) {
            final fixed = Div(
              event: .new(behavior: .translucent, onTap: (_) => taps.add('fixed')),
              child: overlay ? null : viewport,
            );
            return overlay ? Stack(fit: .expand, children: [viewport, fixed]) : fixed;
          },
          children: [
            Div(
              style: tile,
              event: .new(onTap: (_) => taps.add('row')),
            ),
          ],
        ),
      );
      final finger = await catchTail(tester);
      await finger.up(timeStamp: kLongPressTimeout);
      await tester.pumpAndSettle();
      expect(taps, ['fixed']);
    });
  }

  for (final jump in [false, true]) {
    testWidgets('内外两层同时按停，重建时补上的点击仍受内层定位约束 jump=$jump', (tester) async {
      final x = GlobalKey<ScrollState>(), y = GlobalKey<ScrollState>();
      var taps = 0;
      Widget list(bool listen) => Scroll.single(
        key: y,
        child: SizedBox(
          height: 6000,
          child: Row(
            children: [
              SizedBox(
                width: 400,
                child: Scroll.single(
                  key: x,
                  scrollAxis: .horizontal,
                  child: Div(
                    style: const .new(width: 6000, height: 6000),
                    event: .new(onPointerDown: (_) {}, onTap: listen ? (_) => taps++ : null),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await mount(tester, list(false));
      final finger = await catchTail(tester, nested: true);
      expect(x.currentState!.offset, isPositive);
      expect(y.currentState!.offset, isPositive);
      await mount(tester, list(true));
      if (jump) x.currentState!.jumpTo(800);
      await finger.up();
      await tester.pumpAndSettle();
      expect(taps, jump ? 0 : 1);
    });
  }

  // 在真实绘制帧取样，不能用曾经提交过的中间值或最终恢复常态代替。
  Future<int?> alpha(WidgetTester tester) => tester.runAsync(() async {
    final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(frame)).toImage();
    try {
      final data = await image.toByteData(format: .rawRgba);
      return data!.getUint8((image.width * 200 + 200) * 4 + 3);
    } finally {
      image.dispose();
    }
  });

  const animated = Style(onTap: tint, transition: [.field(.bgColor, .new(milliseconds: 150), Curves.linear)]);
  const mixed = Style(
    opacity: 1,
    onTap: .new(bgColor: .new(0xff336699), opacity: .5),
    transition: [.field(.opacity, .new(milliseconds: 150), Curves.linear)],
  );
  const enterOnly = Style(
    onTap: .new(bgColor: .new(0xff336699), transition: [.field(.bgColor, .new(milliseconds: 16), Curves.linear)]),
  );

  for (final mode in ['取消', '混合字段', '只声明进入过渡', '撤声明', '禁用父节点']) {
    testWidgets('轻点绘制与回收：$mode', (tester) async {
      var taps = 0;
      Widget tree({bool changed = false}) => Div(
        disabled: changed && mode == '禁用父节点',
        child: Div(
          style: switch (mode) {
            '取消' => const .new(onTap: tint),
            '混合字段' => mixed,
            '只声明进入过渡' => enterOnly,
            '撤声明' when changed => const .new(),
            _ => animated,
          },
          event: .new(onTapUp: mode == '取消' ? (e) => e.eagerGesture(cancelSelfTap: true) : null, onTap: (_) => taps++),
        ),
      );
      await mount(tester, tree());
      await tester.tapAt(point);
      expect(taps, mode == '取消' ? 0 : 1);
      final replace = mode == '撤声明' || mode == '禁用父节点';
      if (replace) await mount(tester, tree(changed: true));
      await tester.pump();
      await tester.pump(.new(milliseconds: replace ? 75 : 16));
      final visible = mode == '混合字段' || mode == '只声明进入过渡';
      expect(await alpha(tester), visible ? greaterThanOrEqualTo(178) : 0);
      await tester.pump(const .new(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(await alpha(tester), 0);
      expect(EventEngin.debugRetainingHostCount, 0);
    });
  }
}
