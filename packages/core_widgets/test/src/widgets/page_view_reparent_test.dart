import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../cores/div/support/reparent.dart';

void main() {
  Finder page(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  testWidgets('PageView 重挂保留页位置并继续响应程序切换和真实拖拽', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final controller = PageController(initialPage: 1);
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: PageView(
            controller: controller,
            children: [for (var i = 0; i < 3; i++) Div(child: 'page-$i')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(PageView));
    for (var i = 0; i < 3; i++) {
      await reparent(tester, move);
      expect(tester.state(find.byType(PageView)), same(state));
      expect(controller.page, 1);
      controller.jumpToPage(2);
      await tester.pumpAndSettle();
      expect(tester.getRect(page('page-2')).center.dx, closeTo(400, .1));
      await tester.drag(find.byType(PageView), Offset(600, 0));
      await tester.pumpAndSettle();
      expect(controller.page, 1);
      expect(tester.getRect(page('page-1')).center.dx, closeTo(400, .1));
    }
    await tester.pumpWidget(Div());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('PageView 动画中重挂后 Future 能结束且仍可反向切页', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final controller = PageController();
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: PageView(
            controller: controller,
            children: [for (var i = 0; i < 3; i++) Div(child: 'page-$i')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var done = false;
    controller.animateToPage(2, duration: Duration(milliseconds: 300), curve: Curves.easeOut).then((_) => done = true);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 40));
    await reparent(tester, move);
    await tester.pumpAndSettle();
    expect(done, isTrue);
    final back = controller.animateToPage(0, duration: Duration(milliseconds: 300), curve: Curves.easeOut);
    await tester.pumpAndSettle();
    await back;
    expect(controller.page, 0);
    expect(tester.getRect(page('page-0')).center.dx, closeTo(400, .1));
    await tester.pumpWidget(Div());
    controller.dispose();
  });
}
