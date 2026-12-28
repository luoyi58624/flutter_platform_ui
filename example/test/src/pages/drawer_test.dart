import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('首页静止时抽屉卡片立即响应，拉伸回缩中连续下拉不再命中卡片', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(380, 834);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    final drawer = find.byWidgetPredicate((w) => w is Div && w.child == '抽屉');
    final card = find
        .ancestor(of: drawer, matching: find.byWidgetPredicate((w) => w is Div && w.event?.onTap != null))
        .first;
    final box = tester.renderObject<RenderDiv>(card);
    final initial = box.committedResolvedStyle.box.bgColor;
    final point = tester.getCenter(drawer);
    double stretch() => tester.widget<StretchEffect>(find.byType(StretchEffect)).stretchStrength;
    for (var i = 0; i < 3; i++) {
      if (i > 0) {
        expect(stretch(), isPositive);
        expect(card.hitTestable(), findsNothing);
      }
      final drag = await tester.startGesture(point);
      await tester.pump();
      expect(box.committedResolvedStyle.box.bgColor, i == 0 ? isNot(initial) : equals(initial));
      await drag.moveBy(const .new(0, 36));
      await drag.moveBy(const .new(0, 90));
      await tester.pump();
      expect(stretch(), isPositive);
      expect(box.committedResolvedStyle.box.bgColor, initial);
      await drag.up();
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
    }
    await tester.pumpAndSettle();
    expect(card.hitTestable(), findsOneWidget);
    await tester.tap(drawer);
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '从右侧打开'), findsOneWidget);
  });

  testWidgets('窄屏抽屉选择城市后更新页面，取消保留上次结果', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    Future<void> tap(String text) async {
      await ScrollScope.reveal(tester.element(label(text)));
      await tester.tap(label(text));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tap('抽屉');
    await tap('从右侧打开');
    await tap('上海');
    expect(label('当前城市 · 上海'), findsOneWidget);
    await tap('双向连续');
    expect(label('选择城市'), findsOneWidget);
    await tap('取消');
    expect(label('选择城市'), findsNothing);
    expect(label('当前城市 · 上海'), findsOneWidget);
  });
}
