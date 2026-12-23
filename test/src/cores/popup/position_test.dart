import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  testWidgets('默认方位在目标下方居中', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.center),
          child: ElPopup(
            key: popup,
            builder: (_) => const ElView(style: ElStyle(width: 180, height: 100)),
            child: const ElView(style: ElStyle(width: 80, height: 30)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    final geometry = popup.currentState!.geometry!;
    expect(geometry.panelRect.topCenter, geometry.anchorRect.bottomCenter);
  });

  testWidgets('定位回调可读取已布局的后代尺寸和变换', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    final panelKey = GlobalKey(), rowKey = GlobalKey();
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.center),
          child: ElPopup(
            key: popup,
            positionBuilder: (anchor, panelSize) {
              final panel = panelKey.currentContext!.findRenderObject()! as RenderBox;
              final row = rowKey.currentContext!.findRenderObject()! as RenderBox;
              final center = MatrixUtils.transformPoint(row.getTransformTo(panel), row.size.center(Offset.zero));
              return Offset(anchor.left, anchor.center.dy - center.dy);
            },
            builder: (_) => ElView(
              key: panelKey,
              style: ElStyle(padding: const EdgeInsets.only(top: 7, bottom: 11)),
              child: ElView(
                style: ElStyle(transform: ElTransform.scale(1.2)),
                child: ElView(key: rowKey, style: ElStyle(width: 120, height: 30)),
              ),
            ),
            child: const ElView(style: ElStyle(width: 120, height: 28)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getCenter(find.byKey(rowKey)).dy, closeTo(popup.currentState!.geometry!.anchorRect.center.dy, .01));
  });

  testWidgets('十二种首选方位在目标滚动和窗口缩小时重新定位并避让边界', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    void expectInsideViewport(Rect panel) {
      final size = tester.view.physicalSize;
      expect(panel.left, greaterThanOrEqualTo(8 - .001));
      expect(panel.top, greaterThanOrEqualTo(8 - .001));
      expect(panel.right, lessThanOrEqualTo(size.width - 8 + .001));
      expect(panel.bottom, lessThanOrEqualTo(size.height - 8 + .001));
    }

    for (final placement in ElPopupPlacement.values) {
      tester.view.physicalSize = const Size(800, 600);
      final popup = GlobalKey<ElPopupState>();
      final scroll = ScrollController();
      await tester.pumpWidget(
        ElTestApp(
          home: LayoutBuilder(
            builder: (context, constraints) => ElScroll(
              controller: scroll,
              children: [
                ElView(
                  style: ElStyle(height: 1400),
                  child: Stack(
                    children: [
                      Positioned(
                        left: constraints.maxWidth * .45,
                        top: 380,
                        child: ElPopup(
                          key: popup,
                          placement: placement,
                          offset: switch (placement) {
                            .center => Offset.zero,
                            _ when axisDirectionToAxis(placement.side) == Axis.horizontal => const Offset(8, 0),
                            _ => const Offset(0, 8),
                          },
                          builder: (_) => const ElView(style: ElStyle(width: 180, height: 100)),
                          child: const ElView(style: ElStyle(width: 100, height: 32)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      popup.currentState!.open();
      await tester.pumpAndSettle();
      final original = popup.currentState!.geometry!;
      expect(original.direction, placement == .center ? null : placement.side, reason: placement.name);
      expectInsideViewport(original.panelRect);

      // 保持浮层打开，只移动目标，不再次调用 open。
      scroll.jumpTo(300);
      await tester.pumpAndSettle();
      final scrolled = popup.currentState!.geometry!;
      expect(scrolled.anchorRect.top, original.anchorRect.top - 300, reason: placement.name);
      expectInsideViewport(scrolled.panelRect);
      if (placement.side == AxisDirection.up) expect(scrolled.direction, AxisDirection.down);

      // 缩小窗口同时改变目标的布局位置，右侧不足时选择其他可用方向。
      tester.view.physicalSize = const Size(420, 280);
      await tester.pumpAndSettle();
      final resized = popup.currentState!.geometry!;
      expect(resized.anchorRect.left, lessThan(scrolled.anchorRect.left), reason: placement.name);
      expectInsideViewport(resized.panelRect);
      if (placement.side == AxisDirection.right) expect(resized.direction, isNot(AxisDirection.right));
      // 所有侧都不足时，面板本身也要受缩小后的可用范围约束。
      tester.view.physicalSize = const Size(240, 180);
      await tester.pumpAndSettle();
      expectInsideViewport(popup.currentState!.geometry!.panelRect);
      expect(tester.takeException(), isNull, reason: placement.name);
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      scroll.dispose();
    }
  });

  testWidgets('定位回调取得实测面板尺寸，尺寸改变后重新计算位置', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    Rect? target;
    Size? measured;
    Future<void> pump(double height) => tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.center),
          child: ElPopup(
            key: popup,
            matchMinWidth: true,
            positionBuilder: (anchor, panel) {
              target = anchor;
              measured = panel;
              return Offset(anchor.left, anchor.center.dy - panel.height / 2);
            },
            builder: (_) => ElView(style: ElStyle(height: height)),
            child: const ElView(style: ElStyle(width: 120, height: 28)),
          ),
        ),
      ),
    );
    await pump(100);
    popup.currentState!.open();
    await tester.pump();
    expect(measured, const Size(120, 100));
    expect(popup.currentState!.geometry!.panelRect.center, target!.center);
    await pump(180);
    await tester.pump();
    expect(measured, const Size(120, 180));
    expect(popup.currentState!.geometry!.panelRect.center, target!.center);
  });

  testWidgets('自定义位置钳进安全区，普通浮层继续按首选侧翻转', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.bottomRight),
          child: ElPopup(
            key: popup,
            positionBuilder: (_, _) => const Offset(-100, 10000),
            builder: (_) => const ElView(style: ElStyle(width: 180, height: 100)),
            child: const ElView(style: ElStyle(width: 120, height: 28)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    expect(popup.currentState!.geometry!.panelRect, const Rect.fromLTWH(8, 492, 180, 100));
    popup.currentState!.close();
    await tester.pump();
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.bottomRight),
          child: ElPopup(
            key: popup,
            matchMinWidth: true,
            builder: (_) => const ElView(style: ElStyle(height: 100)),
            child: const ElView(style: ElStyle(width: 120, height: 28)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    expect(popup.currentState!.geometry!.direction, AxisDirection.up);
  });
}
