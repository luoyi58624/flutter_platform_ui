import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reparent.dart';

void main() {
  testWidgets('Preview 重挂保留缩放与平移，还原动画和点击命中继续使用相同 RenderObject', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final content = GlobalKey();
    final controller = PreviewController();
    var taps = 0;
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: Preview(
            controller: controller,
            itemCount: 1,
            doubleTapScale: 2,
            onPressed: () => taps++,
            itemBuilder: (_, _) => Div(key: content, child: 'preview'),
          ),
        ),
      ),
    );

    Future<void> zoomAndPan() async {
      final center = tester.getCenter(find.byType(Preview));
      await tester.tapAt(center);
      await tester.pump(Duration(milliseconds: 50));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(controller.scale, 2);
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(Offset(40, 20), timeStamp: Duration(milliseconds: 16));
      await gesture.moveBy(Offset(20, 20), timeStamp: Duration(milliseconds: 32));
      await gesture.moveBy(Offset.zero, timeStamp: Duration(milliseconds: 400));
      await gesture.up(timeStamp: Duration(milliseconds: 416));
      await tester.pumpAndSettle();
      expect(controller.translation, isNot(Offset.zero));
    }

    await zoomAndPan();
    final render = tester.renderObject<RenderBox>(find.byKey(content));
    for (var i = 0; i < 3; i++) {
      final translation = controller.translation;
      await reparent(tester, move);
      expect(controller.scale, 2);
      expect(controller.translation, translation);
      expect(tester.renderObject(find.byKey(content)), same(render));
      await tester.tapAt(Offset(400, 300));
      await tester.pump(Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(taps, i + 1);
      controller.resetTransform();
      await tester.pumpAndSettle();
      expect(controller.scale, 1);
      expect(controller.translation, Offset.zero);
      await zoomAndPan();
    }
    await tester.pumpWidget(Div());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });
}
