import 'package:base_ui/base_ui.dart';
import 'package:flutter/animation.dart' as flutter show Animation;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _GeometryProbe extends ElPopupTransition {
  const _GeometryProbe([this.onGeometry]) : super(duration: Duration.zero);

  final ValueChanged<ElPopupGeometry?>? onGeometry;

  @override
  Widget build(BuildContext context, flutter.Animation<double> animation, Widget child) {
    final geometry = ElPopup.watch(context)?.geometry;
    onGeometry?.call(geometry);
    return ScaleTransition(
      scale: const AlwaysStoppedAnimation(1),
      alignment: geometry?.origin ?? Alignment.topCenter,
      child: child,
    );
  }
}

void main() {
  testWidgets('十二种外侧定位按目标的角点或边中点起步，翻转和镜像后按实际落点计算', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    ElPopupGeometry? geometry;
    Future<void> check(ElPopupPlacement placement, Alignment point, {Offset at = const Offset(350, 260)}) async {
      await tester.pumpWidget(
        ElTestApp(
          home: Stack(
            children: [
              Positioned(
                left: at.dx,
                top: at.dy,
                child: ElPopup(
                  key: popup,
                  placement: placement,
                  transition: _GeometryProbe((value) => geometry = value),
                  builder: (_) => const Div(style: Style(width: 180, height: 100)),
                  child: const Div(style: Style(width: 100, height: 40)),
                ),
              ),
            ],
          ),
        ),
      );
      popup.currentState!.open();
      await tester.pump();
      final result = geometry!;
      expect(result.origin.withinRect(result.panelRect), point.withinRect(result.anchorRect), reason: placement.name);
    }

    await check(.leftStart, .topLeft);
    await check(.left, .centerLeft);
    await check(.leftEnd, .bottomLeft);
    await check(.rightStart, .topRight);
    await check(.right, .centerRight);
    await check(.rightEnd, .bottomRight);
    await check(.topStart, .topLeft);
    await check(.top, .topCenter);
    await check(.topEnd, .topRight);
    await check(.bottomStart, .bottomLeft);
    await check(.bottom, .bottomCenter);
    await check(.bottomEnd, .bottomRight);
    // 仅主轴翻转、仅交叉轴镜像、两轴同时变化。
    await check(.leftStart, .topRight, at: const Offset(8, 260));
    await check(.leftStart, .bottomLeft, at: const Offset(350, 540));
    await check(.leftStart, .bottomRight, at: const Offset(8, 540));
  });

  testWidgets('首次可见帧已经包含实际方向和动画原点，下一帧不补建内容', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    var builds = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Stack(
          children: [
            Positioned(
              left: 8,
              top: 260,
              child: ElPopup(
                key: popup,
                placement: .left,
                offset: const Offset(8, 0),
                transition: const _GeometryProbe(),
                builder: (context) {
                  builds++;
                  final side = ElPopup.watch(context)?.geometry?.direction?.name ?? 'pending';
                  return Div(
                    style: Style(width: 180, height: 100),
                    child: Div(child: 'Actual: $side'),
                  );
                },
                child: const Div(style: Style(width: 100, height: 40)),
              ),
            ),
          ],
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    expect(find.byWidgetPredicate((widget) => widget is Div && widget.child == 'Actual: right'), findsOneWidget);
    expect(tester.widget<ScaleTransition>(find.byType(ScaleTransition)).alignment, Alignment.centerLeft);
    final first = popup.currentState!.geometry;
    final firstBuilds = builds;
    await tester.pump();
    expect(builds, firstBuilds);
    expect(popup.currentState!.geometry, first);
    expect(tester.takeException(), isNull);
  });

  testWidgets('覆盖、居中及自定义选中行的动画原点取最终面板内的目标中心', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    ElPopupGeometry? geometry;
    Future<void> show(ElPopupPlacement placement, {double? rowCenter}) async {
      await tester.pumpWidget(
        ElTestApp(
          home: Div(
            style: Style(alignment: Alignment.center),
            child: ElPopup(
              key: popup,
              placement: placement,
              overlapTarget: true,
              positionBuilder: rowCenter == null
                  ? null
                  : (target, size) => Offset(target.left, target.center.dy - rowCenter),
              transition: _GeometryProbe((value) => geometry = value),
              builder: (_) => const Div(style: Style(width: 200, height: 100)),
              child: const Div(style: Style(width: 100, height: 40)),
            ),
          ),
        ),
      );
      popup.currentState!.open();
      await tester.pump();
      expect(geometry!.origin.withinRect(geometry!.panelRect), geometry!.anchorRect.center);
    }

    await show(.bottomEnd);
    expect(geometry!.direction, AxisDirection.down);
    expect(geometry!.origin, const Alignment(.5, -.6));
    await show(.center);
    expect(geometry!.direction, isNull);
    expect(geometry!.origin, Alignment.center);
    await show(.bottomStart, rowCenter: 75);
    expect(geometry!.direction, isNull);
    expect(geometry!.origin, const Alignment(-.5, .5));
  });

  testWidgets('气泡第一帧绘制就包含箭头，而不是下一帧才补上', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: ElPopup(
            key: popup,
            offset: const Offset(0, 12),
            builder: (_) => const ElPopupBubble(
              color: Color(0xff226688),
              radius: BorderRadius.all(Radius.circular(8)),
              child: Div(style: Style(width: 180, height: 80)),
            ),
            child: const Div(style: Style(width: 100, height: 40)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    final paint = tester.widget<CustomPaint>(
      find.descendant(of: find.byType(ElPopupBubble), matching: find.byType(CustomPaint)),
    );
    // 检查首帧真正交给绘制层的数据，而不是第二次 pump 后的 State。
    final painter = paint.painter as dynamic;
    expect(painter.geometry, isNotNull);
    expect(painter.geometry, popup.currentState!.geometry);
    expect(tester.takeException(), isNull);
  });
}
