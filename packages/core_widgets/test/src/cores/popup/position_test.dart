import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  for (final pointer in [false, true]) {
    testWidgets('根浮层跟踪已被正文消费的键盘，保留局部字号且不重建正文 pointer=$pointer', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(800, 1200);
      addTearDown(tester.view.reset);
      final key = GlobalKey<PopupState>();
      var builds = 0;
      Widget panel(BuildContext context) {
        builds++;
        expect(MediaQuery.textScalerOf(context).scale(10), 15);
        return const SizedBox(width: 600, height: 800);
      }

      const target = SizedBox.square(dimension: 40);
      await tester.pumpWidget(
        ElTestApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(400, 600), textScaler: TextScaler.linear(1.5)),
            child: Center(
              child: pointer
                  ? Popup.pointer(key: key, builder: panel, child: target)
                  : Popup(key: key, builder: panel, viewportPadding: EdgeInsets.zero, child: target),
            ),
          ),
        ),
      );
      key.currentState!.open(position: pointer ? const Offset(200, 300) : null);
      await tester.pumpAndSettle();
      Rect panelRect() => key.currentState!.geometry!.panelRect;
      expect(panelRect(), const Rect.fromLTRB(0, 0, 400, 600));
      final initial = builds;
      tester.view.viewInsets = const FakeViewPadding(bottom: 420);
      tester.view.padding = const FakeViewPadding(left: 16, top: 48, right: 32);
      await tester.pump();
      expect(panelRect(), const Rect.fromLTRB(8, 24, 384, 390));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(panelRect().bottom, 450);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(panelRect().bottom, 600);
      expect(builds, initial);
      key.currentState!.close(immediate: true);
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.pumpAndSettle();
      key.currentState!.open(position: pointer ? const Offset(200, 300) : null);
      await tester.pumpAndSettle();
      expect(panelRect().bottom, 420);
      tester.view.resetViewInsets();
      await tester.pump();
      expect(panelRect().bottom, 600, reason: '不能把打开时已有的键盘高度当成新的下限');
    });
  }

  testWidgets('仅限高策略让出锚点，最小可读高度放不下时退回视口约束', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 400);
    tester.view.viewInsets = const FakeViewPadding(bottom: 100);
    addTearDown(tester.view.reset);
    Future<PopupGeometry> show(double? floor) async {
      final key = GlobalKey<PopupState>();
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: Popup(
              key: key,
              offset: const Offset(0, 8),
              anchorPolicy: floor == null ? null : (hideWhenClipped: true, sideWidthFloor: null, minPanelHeight: floor),
              builder: (_) => const SizedBox(width: 140, height: 700),
              child: const SizedBox.square(dimension: 48),
            ),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pump();
      return key.currentState!.geometry!;
    }

    final bounded = await show(40);
    expect(bounded.direction, AxisDirection.up);
    expect(bounded.panelRect.top, 8);
    expect(bounded.panelRect.bottom, bounded.anchorRect.top - 8);
    final normal = await show(null);
    expect(normal.panelRect.height, 284);
    expect(normal.panelRect.overlaps(normal.anchorRect), isTrue);
    expect((await show(240)).panelRect, normal.panelRect);
  });

  testWidgets('默认方位在目标下方居中', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: popup,
            builder: (_) => const Div(style: Style(width: 180, height: 100)),
            child: const Div(style: Style(width: 80, height: 30)),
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
    final popup = GlobalKey<PopupState>();
    final panelKey = GlobalKey(), rowKey = GlobalKey();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: popup,
            positionBuilder: (anchor, panelSize) {
              final panel = panelKey.currentContext!.findRenderObject()! as RenderBox;
              final row = rowKey.currentContext!.findRenderObject()! as RenderBox;
              final center = MatrixUtils.transformPoint(row.getTransformTo(panel), row.size.center(Offset.zero));
              return Offset(anchor.left, anchor.center.dy - center.dy);
            },
            builder: (_) => Div(
              key: panelKey,
              style: Style(padding: const EdgeInsets.only(top: 7, bottom: 11)),
              child: Div(
                style: Style(transform: Transform.scale(1.2)),
                child: Div(key: rowKey, style: Style(width: 120, height: 30)),
              ),
            ),
            child: const Div(style: Style(width: 120, height: 28)),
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

    for (final placement in PopupPlacement.values) {
      tester.view.physicalSize = const Size(800, 600);
      final popup = GlobalKey<PopupState>();
      final scroll = ScrollController();
      await tester.pumpWidget(
        ElTestApp(
          home: LayoutBuilder(
            builder: (context, constraints) => Scroll(
              controller: scroll,
              children: [
                Div(
                  style: Style(height: 1400),
                  child: Stack(
                    children: [
                      Positioned(
                        left: constraints.maxWidth * .45,
                        top: 380,
                        child: Popup(
                          key: popup,
                          placement: placement,
                          offset: switch (placement) {
                            .center => Offset.zero,
                            _ when axisDirectionToAxis(placement.side) == Axis.horizontal => const Offset(8, 0),
                            _ => const Offset(0, 8),
                          },
                          builder: (_) => const Div(style: Style(width: 180, height: 100)),
                          child: const Div(style: Style(width: 100, height: 32)),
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
      await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
      scroll.dispose();
    }
  });

  testWidgets('定位回调取得实测面板尺寸，尺寸改变后重新计算位置', (tester) async {
    final popup = GlobalKey<PopupState>();
    Rect? target;
    Size? measured;
    Future<void> pump(double height) => tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: popup,
            matchMinWidth: true,
            positionBuilder: (anchor, panel) {
              target = anchor;
              measured = panel;
              return Offset(anchor.left, anchor.center.dy - panel.height / 2);
            },
            builder: (_) => Div(style: Style(height: height)),
            child: const Div(style: Style(width: 120, height: 28)),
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
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.bottomRight),
          child: Popup(
            key: popup,
            positionBuilder: (_, _) => const Offset(-100, 10000),
            builder: (_) => const Div(style: Style(width: 180, height: 100)),
            child: const Div(style: Style(width: 120, height: 28)),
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
        home: Div(
          style: Style(alignment: Alignment.bottomRight),
          child: Popup(
            key: popup,
            matchMinWidth: true,
            builder: (_) => const Div(style: Style(height: 100)),
            child: const Div(style: Style(width: 120, height: 28)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    expect(popup.currentState!.geometry!.direction, AxisDirection.up);
  });
}
