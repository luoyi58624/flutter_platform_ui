import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

const _panelKey = ValueKey('strict-popup-panel');
const _anchorKey = ValueKey('strict-popup-anchor');
const _center = Rect.fromLTWH(350, 260, 100, 40);
const _natural = Size(180, 100);

// 手写预期坐标，避免把被测定位算法复制成测试中的另一个实现。
const _centerCases = <ElPopupPlacement, (Rect, Offset)>{
  ElPopupPlacement.top: (Rect.fromLTWH(310, 152, 180, 100), Offset(90, 100)),
  ElPopupPlacement.topStart: (Rect.fromLTWH(350, 152, 180, 100), Offset(50, 100)),
  ElPopupPlacement.topEnd: (Rect.fromLTWH(270, 152, 180, 100), Offset(130, 100)),
  ElPopupPlacement.bottom: (Rect.fromLTWH(310, 308, 180, 100), Offset(90, 0)),
  ElPopupPlacement.bottomStart: (Rect.fromLTWH(350, 308, 180, 100), Offset(50, 0)),
  ElPopupPlacement.bottomEnd: (Rect.fromLTWH(270, 308, 180, 100), Offset(130, 0)),
  ElPopupPlacement.left: (Rect.fromLTWH(162, 230, 180, 100), Offset(180, 50)),
  ElPopupPlacement.leftStart: (Rect.fromLTWH(162, 260, 180, 100), Offset(180, 20)),
  ElPopupPlacement.leftEnd: (Rect.fromLTWH(162, 200, 180, 100), Offset(180, 80)),
  ElPopupPlacement.right: (Rect.fromLTWH(458, 230, 180, 100), Offset(0, 50)),
  ElPopupPlacement.rightStart: (Rect.fromLTWH(458, 260, 180, 100), Offset(0, 20)),
  ElPopupPlacement.rightEnd: (Rect.fromLTWH(458, 200, 180, 100), Offset(0, 80)),
};

void _screen(WidgetTester tester, {Size size = const Size(800, 600), double dpr = 1}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = size * dpr;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void _rect(Rect actual, Rect expected, {String? reason}) {
  expect(actual.left, closeTo(expected.left, .001), reason: reason);
  expect(actual.top, closeTo(expected.top, .001), reason: reason);
  expect(actual.right, closeTo(expected.right, .001), reason: reason);
  expect(actual.bottom, closeTo(expected.bottom, .001), reason: reason);
}

Future<ElPopupGeometry> _pump(
  WidgetTester tester,
  GlobalKey<ElPopupState> popup, {
  ElPopupPlacement placement = ElPopupPlacement.bottom,
  Rect target = _center,
  Size panel = _natural,
  TextDirection textDirection = TextDirection.ltr,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets insets = EdgeInsets.zero,
  Offset? offset,
  double crossOffset = 0,
  bool matchMinWidth = false,
  bool overlapTarget = false,
  EdgeInsets viewportPadding = const EdgeInsets.all(8),
}) async {
  await tester.pumpWidget(
    ElTestApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: padding, viewInsets: insets),
        child: Directionality(textDirection: textDirection, child: child!),
      ),
      home: Stack(
        children: [
          Positioned.fromRect(
            rect: target,
            child: ElPopup(
              key: popup,
              placement: placement,
              offset:
                  offset ??
                  switch (placement) {
                    _ when overlapTarget || placement == .center => Offset.zero,
                    _ when axisDirectionToAxis(placement.side) == Axis.horizontal => const Offset(8, 0),
                    _ => const Offset(0, 8),
                  },
              crossOffset: crossOffset,
              matchMinWidth: matchMinWidth,
              overlapTarget: overlapTarget,
              viewportPadding: viewportPadding,
              builder: (_) => ElView(
                key: _panelKey,
                style: ElStyle(width: panel.width, height: panel.height),
              ),
              child: const ElView(
                key: _anchorKey,
                style: ElStyle(width: '100%', height: '100%'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  if (!popup.currentState!.isOpen) popup.currentState!.open();
  await tester.pump();
  await tester.pump();
  final geometry = popup.currentState!.geometry!;
  // 同时检查真正的 RenderBox，不能只相信组件报告的几何数据。
  _rect(tester.getRect(find.byKey(_panelKey)), geometry.panelRect);
  expect(geometry.arrowTarget.dx.isFinite && geometry.arrowTarget.dy.isFinite, isTrue);
  expect(tester.takeException(), isNull);
  return geometry;
}

void main() {
  testWidgets('覆盖模式从目标同名边展开，保留十二种对齐且不使用外侧间距', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    const origins = <ElPopupPlacement, Offset>{
      .top: Offset(310, 200),
      .topStart: Offset(350, 200),
      .topEnd: Offset(270, 200),
      .bottom: Offset(310, 260),
      .bottomStart: Offset(350, 260),
      .bottomEnd: Offset(270, 260),
      .left: Offset(270, 230),
      .leftStart: Offset(270, 260),
      .leftEnd: Offset(270, 200),
      .right: Offset(350, 230),
      .rightStart: Offset(350, 260),
      .rightEnd: Offset(350, 200),
      .center: Offset(310, 230),
    };
    for (final entry in origins.entries) {
      final result = await _pump(tester, popup, placement: entry.key, overlapTarget: true);
      _rect(result.panelRect, entry.value & _natural, reason: entry.key.name);
      expect(result.anchorRect, _center);
      expect(result.direction, entry.key == .center ? null : entry.key.side);
    }
  });

  testWidgets('展开时切换覆盖和边距，翻转与最终坐标使用相同边界', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    const target = Rect.fromLTWH(700, 492, 80, 40);
    Future<ElPopupGeometry> show({bool overlap = true, double bottom = 8}) => _pump(
      tester,
      popup,
      target: target,
      placement: .bottomEnd,
      overlapTarget: overlap,
      viewportPadding: EdgeInsets.only(bottom: bottom),
    );
    expect((await show(overlap: false)).direction, AxisDirection.up);
    final fits = await show();
    expect(fits.direction, AxisDirection.down);
    expect(fits.panelRect.topRight, target.topRight);
    final flipped = await show(bottom: 8.25);
    expect(flipped.direction, AxisDirection.up);
    expect(flipped.panelRect.bottomRight, target.bottomRight);
  });

  testWidgets('额外边距叠加安全区和键盘，极限边距不会产生负尺寸', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    final full = await _pump(
      tester,
      popup,
      panel: const Size(900, 800),
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      insets: const EdgeInsets.only(bottom: 180),
      viewportPadding: const EdgeInsets.fromLTRB(5, 10, 15, 20),
    );
    _rect(full.panelRect, const Rect.fromLTRB(5, 30, 785, 400));
    final tiny = await _pump(tester, popup, viewportPadding: const EdgeInsets.only(left: 2000, bottom: 1800));
    _rect(tiny.panelRect, const Rect.fromLTWH(800, 0, 0, 0));
  });

  testWidgets('center 覆盖锚点，靠近四角只平移，切换方位恢复外侧定位', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    for (final (target, origin) in [
      (_center, const Offset(310, 230)),
      (const Rect.fromLTWH(0, 0, 48, 48), const Offset(8, 8)),
      (const Rect.fromLTWH(752, 0, 48, 48), const Offset(612, 8)),
      (const Rect.fromLTWH(0, 552, 48, 48), const Offset(8, 492)),
      (const Rect.fromLTWH(752, 552, 48, 48), const Offset(612, 492)),
    ]) {
      final result = await _pump(tester, popup, placement: .center, target: target);
      _rect(result.panelRect, origin & _natural);
    }
    await _pump(tester, popup, placement: .center);
    _rect((await _pump(tester, popup)).panelRect, const Offset(310, 308) & _natural);
    expect(ElPopupPlacement.center.flipped, ElPopupPlacement.center);
    expect(ElPopupPlacement.center.crossFlipped, ElPopupPlacement.center);
  });

  testWidgets('十二方位连续缩放和移动只在主轴翻转，完全滚出后仍按锚点位移跟随', (tester) async {
    _screen(tester);
    for (final placement in ElPopupPlacement.values) {
      final popup = GlobalKey<ElPopupState>();
      for (final size in [const Size(800, 600), const Size(380, 220), const Size(620, 360)]) {
        tester.view.physicalSize = size;
        ElPopupGeometry? last;
        for (final point in [
          const Offset(8, 8),
          Offset(size.width / 2 - 50, size.height / 2 - 20),
          Offset(size.width - 108, size.height - 48),
        ]) {
          last = await _pump(tester, popup, placement: placement, target: point & const Size(100, 40));
          if (placement == .center) {
            expect(last.direction, isNull);
          } else {
            expect(axisDirectionToAxis(last.direction!), axisDirectionToAxis(placement.side), reason: placement.name);
          }
          expect(last.panelRect.size, _natural, reason: placement.name);
          expect((Offset.zero & size).contains(last.panelRect.topLeft), isTrue);
          expect(last.panelRect.right, lessThanOrEqualTo(size.width - 8));
          expect(last.panelRect.bottom, lessThanOrEqualTo(size.height - 8));
        }
        final visible = last!;
        for (final shift in [const Offset(-1000, -1000), const Offset(1000, 1000)]) {
          final outside = await _pump(tester, popup, placement: placement, target: visible.anchorRect.shift(shift));
          expect(outside.direction, visible.direction, reason: placement.name);
          _rect(outside.panelRect, visible.panelRect.shift(shift), reason: placement.name);
          expect(popup.currentState!.isOpen, isTrue);
        }
        final restored = await _pump(tester, popup, placement: placement, target: visible.anchorRect);
        _rect(restored.panelRect, visible.panelRect, reason: placement.name);
      }
    }
  });

  for (final dpr in [1.0, 1.5, 2.0, 3.0]) {
    testWidgets('十二方位的面板、锚点与箭头坐标精确，DPR=$dpr', (tester) async {
      _screen(tester, dpr: dpr);
      for (final entry in _centerCases.entries) {
        final geometry = await _pump(tester, GlobalKey<ElPopupState>(), placement: entry.key);
        _rect(geometry.anchorRect, _center, reason: entry.key.name);
        _rect(geometry.panelRect, entry.value.$1, reason: entry.key.name);
        expect(geometry.direction, entry.key.side, reason: entry.key.name);
        expect(geometry.arrowTarget, entry.value.$2, reason: entry.key.name);
      }
    });
  }

  testWidgets('十二方位在四边必须翻到对侧，保留尺寸和八像素间距', (tester) async {
    _screen(tester);
    for (final placement in _centerCases.keys) {
      final target = switch (placement.side) {
        AxisDirection.up => const Rect.fromLTWH(350, 12, 100, 40),
        AxisDirection.down => const Rect.fromLTWH(350, 548, 100, 40),
        AxisDirection.left => const Rect.fromLTWH(12, 260, 100, 40),
        AxisDirection.right => const Rect.fromLTWH(688, 260, 100, 40),
      };
      final result = await _pump(tester, GlobalKey<ElPopupState>(), placement: placement, target: target);
      expect(result.direction, placement.flipped.side, reason: placement.name);
      expect(result.panelRect.size, _natural, reason: placement.name);
      final gap = switch (result.direction!) {
        AxisDirection.up => target.top - result.panelRect.bottom,
        AxisDirection.down => result.panelRect.top - target.bottom,
        AxisDirection.left => target.left - result.panelRect.right,
        AxisDirection.right => result.panelRect.left - target.right,
      };
      expect(gap, 8, reason: placement.name);
    }
  });

  testWidgets('面板内容变大可翻转，缩小后沿用实际展开边，直到定位条件改变', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    const target = Rect.fromLTWH(350, 420, 100, 40);
    final small = await _pump(tester, popup, target: target);
    expect(small.direction, AxisDirection.down);
    final large = await _pump(tester, popup, target: target, panel: const Size(180, 220));
    expect(large.direction, AxisDirection.up);
    final filtered = await _pump(tester, popup, target: target);
    expect(filtered.direction, AxisDirection.up);
    expect(filtered.panelRect.bottom, large.panelRect.bottom);
    expect(filtered.panelRect.height, _natural.height);
    final moved = await _pump(tester, popup, target: _center);
    expect(moved.direction, AxisDirection.down);
  });

  testWidgets('恰好放下不翻转，少四分之一像素就翻转，恢复空间后返回首选侧', (tester) async {
    _screen(tester);
    for (final placement in _centerCases.keys) {
      final popup = GlobalKey<ElPopupState>();
      final (target, step) = switch (placement.side) {
        AxisDirection.up => (const Rect.fromLTWH(350, 116, 100, 40), const Offset(0, -.25)),
        AxisDirection.down => (const Rect.fromLTWH(350, 444, 100, 40), const Offset(0, .25)),
        AxisDirection.left => (const Rect.fromLTWH(196, 260, 100, 40), const Offset(-.25, 0)),
        AxisDirection.right => (const Rect.fromLTWH(504, 260, 100, 40), const Offset(.25, 0)),
      };
      final fits = await _pump(tester, popup, placement: placement, target: target);
      expect(fits.direction, placement.side, reason: placement.name);
      final flipped = await _pump(tester, popup, placement: placement, target: target.shift(step));
      expect(flipped.direction, placement.flipped.side, reason: placement.name);
      expect(flipped.panelRect.size, _natural);
      final restored = await _pump(tester, popup, placement: placement, target: target);
      _rect(restored.panelRect, fits.panelRect, reason: placement.name);
      expect(restored.direction, placement.side);
      expect(popup.currentState!.isOpen, isTrue);
    }
  });

  testWidgets('十二方位起止对齐越界时先镜像对齐，居中无法镜像时才钳制', (tester) async {
    _screen(tester);
    for (final placement in ElPopupPlacement.values) {
      final vertical = axisDirectionToAxis(placement.side) == Axis.vertical;
      final target = vertical ? const Rect.fromLTWH(700, 260, 80, 40) : const Rect.fromLTWH(350, 530, 100, 40);
      final result = await _pump(tester, GlobalKey<ElPopupState>(), placement: placement, target: target);
      expect(result.direction, placement == .center ? null : placement.side, reason: placement.name);
      // 居中超边界时贴近安全边；起止对齐应保持目标末端，而不是直接贴窗口边。
      final alignment = vertical ? placement.align.x : placement.align.y;
      final expected = vertical ? (alignment == 0 ? 612.0 : 600.0) : (alignment == 0 ? 492.0 : 470.0);
      expect(vertical ? result.panelRect.left : result.panelRect.top, expected, reason: placement.name);
    }
  });

  testWidgets('打开时切换方位立即重新定位，RTL 下仍按物理边对齐', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    final start = await _pump(tester, popup, placement: .bottomStart, textDirection: .rtl);
    expect(start.panelRect.left, _center.left);
    final end = await _pump(tester, popup, placement: .bottomEnd, textDirection: .rtl);
    expect(end.panelRect.right, _center.right);
    final left = await _pump(tester, popup, placement: .leftEnd, textDirection: .rtl);
    expect(left.panelRect.right, _center.left - 8);
    expect(left.panelRect.bottom, _center.bottom);
  });

  testWidgets('键盘出现和消失时同一打开面板在安全区内翻转并精确恢复', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    const target = Rect.fromLTWH(350, 300, 100, 40);
    final original = await _pump(tester, popup, target: target);
    _rect(original.panelRect, const Rect.fromLTWH(310, 348, 180, 100));
    final keyboard = await _pump(
      tester,
      popup,
      target: target,
      padding: const EdgeInsets.fromLTRB(20, 30, 40, 50),
      insets: const EdgeInsets.only(bottom: 240),
    );
    expect(keyboard.direction, AxisDirection.up);
    _rect(keyboard.panelRect, const Rect.fromLTWH(310, 192, 180, 100));
    final restored = await _pump(tester, popup, target: target);
    _rect(restored.panelRect, original.panelRect);
  });

  testWidgets('面板偏移与交叉轴偏移叠加，锚点仍为目标原始位置', (tester) async {
    _screen(tester);
    final result = await _pump(tester, GlobalKey<ElPopupState>(), offset: const Offset(20, -10), crossOffset: 24);
    _rect(result.anchorRect, _center);
    _rect(result.panelRect, const Rect.fromLTWH(354, 290, 180, 100));
  });

  testWidgets('连续亚像素滚动每帧精确跟随，报告坐标与实际渲染一致且内容不重建', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var builds = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: ElScroll(
          controller: scroll,
          children: [
            ElView(
              style: ElStyle(height: 1400),
              child: Stack(
                children: [
                  Positioned(
                    left: 200,
                    top: 220,
                    child: ElPopup(
                      key: popup,
                      offset: const Offset(0, 8),
                      builder: (context) {
                        expect(ElPopup.of(context), same(popup.currentState));
                        builds++;
                        return const ElView(key: _panelKey, style: ElStyle(width: 180, height: 100));
                      },
                      child: const ElView(style: ElStyle(width: 100, height: 40)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    await tester.pump();
    for (final offset in [0.0, .25, .5, 30.75, 100.0, 190.25, 80.5, 0.0]) {
      scroll.jumpTo(offset);
      await tester.pump();
      final expected = Rect.fromLTWH(160, 268 - offset, 180, 100);
      _rect(tester.getRect(find.byKey(_panelKey)), expected, reason: '$offset, first frame');
      _rect(popup.currentState!.geometry!.panelRect, expected);
      await tester.pump();
      _rect(tester.getRect(find.byKey(_panelKey)), expected, reason: '$offset, next frame');
      expect(builds, 1, reason: '$offset');
    }
  });

  testWidgets('最小同宽保持内容自然宽度，窗口不足时受可用区域约束', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    final minimum = await _pump(tester, popup, panel: const Size(60, 100), matchMinWidth: true);
    expect(minimum.panelRect.width, 100);
    final natural = await _pump(tester, popup, matchMinWidth: true);
    expect(natural.panelRect.width, 180);
    final unbound = await _pump(tester, popup, panel: const Size(60, 100));
    expect(unbound.panelRect.width, 60);
    tester.view.physicalSize = const Size(80, 100);
    final clamped = await _pump(tester, popup, target: const Rect.fromLTWH(0, 30, 100, 20), matchMinWidth: true);
    expect(clamped.panelRect.width, 64);
    expect(clamped.panelRect.left, 8);
  });

  testWidgets('四边都放不下时十二方位仍在窗口内，极小窗口没有负尺寸或非有限坐标', (tester) async {
    _screen(tester);
    for (final size in [const Size(80, 60), const Size(12, 10)]) {
      tester.view.physicalSize = size;
      for (final placement in ElPopupPlacement.values) {
        final result = await _pump(tester, GlobalKey<ElPopupState>(), placement: placement, target: Offset.zero & size);
        final expected = size.width > 16
            ? const Rect.fromLTWH(8, 8, 64, 44)
            : Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
        _rect(result.panelRect, expected, reason: '${placement.name} $size');
        expect(result.panelRect.width.isFinite && result.panelRect.height.isFinite, isTrue);
      }
    }
  });

  testWidgets('左侧不足且右侧较大也放不下时，保持原尺寸向目标偏移', (tester) async {
    _screen(tester);
    final result = await _pump(
      tester,
      GlobalKey<ElPopupState>(),
      placement: ElPopupPlacement.left,
      target: const Rect.fromLTWH(280, 240, 160, 120),
      panel: const Size(600, 400),
    );
    expect(result.direction, AxisDirection.right);
    expect(result.panelRect.size, const Size(600, 400));
    _rect(result.panelRect, const Rect.fromLTWH(192, 100, 600, 400));
    expect(result.panelRect.overlaps(result.anchorRect), isTrue);
    expect(result.arrowTarget, const Offset(0, 200));
  });

  testWidgets('十二种方位在任何单侧都不足时均保留能被整个 Overlay 容纳的尺寸', (tester) async {
    _screen(tester);
    for (final placement in _centerCases.keys) {
      final result = await _pump(
        tester,
        GlobalKey<ElPopupState>(),
        placement: placement,
        target: const Rect.fromLTWH(280, 240, 160, 120),
        panel: const Size(600, 400),
      );
      // 不跨轴兜底。水平选更宽裕的右侧；上下空间相等时保留首选侧。
      final horizontal = axisDirectionToAxis(placement.side) == Axis.horizontal;
      expect(result.direction, horizontal ? AxisDirection.right : placement.side, reason: placement.name);
      final x = horizontal
          ? 192.0
          : switch (placement.align.x) {
              -1 => 192.0,
              1 => 8.0,
              _ => 60.0,
            };
      final y = horizontal
          ? switch (placement.align.y) {
              -1 => 192.0,
              1 => 8.0,
              _ => 100.0,
            }
          : placement.side == AxisDirection.up
          ? 8.0
          : 192.0;
      _rect(result.panelRect, Rect.fromLTWH(x, y, 600, 400), reason: placement.name);
    }
  });

  testWidgets('向左、上、下展开但放不下时，也只能平移而不能挤压内容', (tester) async {
    _screen(tester);
    const cases = [
      (ElPopupPlacement.right, Rect.fromLTWH(360, 240, 160, 120), AxisDirection.left, Rect.fromLTWH(8, 100, 600, 400)),
      (ElPopupPlacement.top, Rect.fromLTWH(280, 180, 160, 120), AxisDirection.down, Rect.fromLTWH(60, 192, 600, 400)),
      (ElPopupPlacement.bottom, Rect.fromLTWH(280, 300, 160, 120), AxisDirection.up, Rect.fromLTWH(60, 8, 600, 400)),
    ];
    for (final (placement, target, side, expected) in cases) {
      final result = await _pump(
        tester,
        GlobalKey<ElPopupState>(),
        placement: placement,
        target: target,
        panel: const Size(600, 400),
      );
      expect(result.direction, side);
      _rect(result.panelRect, expected, reason: placement.name);
    }
  });

  testWidgets('只有面板超出整个 Overlay 可用范围时才限制对应尺寸', (tester) async {
    _screen(tester);
    final popup = GlobalKey<ElPopupState>();
    final larger = await _pump(tester, popup, panel: const Size(900, 700));
    _rect(larger.panelRect, const Rect.fromLTWH(8, 8, 784, 584));
    final tall = await _pump(tester, popup, panel: const Size(600, 700));
    expect(tall.panelRect.size, const Size(600, 584));
    final restored = await _pump(tester, popup, panel: const Size(600, 400));
    expect(restored.panelRect.size, const Size(600, 400));
  });

  testWidgets('主轴空间不足时只能在对侧偏移，不能跳到第三种方向', (tester) async {
    _screen(tester);
    for (final placement in [ElPopupPlacement.left, ElPopupPlacement.right]) {
      final result = await _pump(tester, GlobalKey<ElPopupState>(), placement: placement, panel: const Size(600, 80));
      expect(result.direction, placement.side);
      expect(result.panelRect.size, const Size(600, 80));
    }
    final result = await _pump(
      tester,
      GlobalKey<ElPopupState>(),
      placement: ElPopupPlacement.top,
      panel: const Size(120, 400),
    );
    expect(result.direction, AxisDirection.down);
    _rect(result.panelRect, const Rect.fromLTWH(340, 192, 120, 400));
  });
}
