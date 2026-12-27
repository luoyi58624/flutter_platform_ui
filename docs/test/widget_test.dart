import 'package:core_widgets/cores.dart' show Div, EventEngin;
import 'package:docs/examples/host.dart';
import 'package:docs/preview.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(Object value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  Future<void> preview(WidgetTester tester, Widget child) =>
      tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: child));

  testWidgets('Div 选中后替换文字，键盘也能激活', (tester) async {
    await preview(tester, divChoice());
    await tester.tap(label('＋  关注更新'));
    await tester.pumpAndSettle();
    expect(label('✓  已关注'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(label('＋  关注更新'), findsOneWidget);
  });

  testWidgets('Div 保持原节点，更新动态文本', (tester) async {
    await preview(tester, divLive());
    final node = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.child is ValueNotifier<int>));
    final count = node.child as ValueNotifier<int>;
    expect(count.value, 0);
    await tester.tap(label('点击签到'));
    await tester.pumpAndSettle();
    expect(count.value, 1);
    expect(find.byWidget(node), findsOneWidget);
  });

  testWidgets('EventEngin 只绑定一次，重建保留引擎，卸载释放宿主', (tester) async {
    await preview(tester, eventHost());
    final box = find.byType(InputBox);
    final render = tester.renderObject<RenderInputBox>(box);
    final initial = render.input.event;
    await tester.tapAt(tester.getTopLeft(box) + const Offset(80, 32));
    await tester.pumpAndSettle();
    expect(find.text('x  80    y  32'), findsOneWidget);
    expect(EventEngin.of(render), same(render.input));
    expect(render.input.event, isNot(same(initial)));
    await tester.pumpWidget(const SizedBox());
    expect(EventEngin.of(render), isNull);
  });

  testWidgets('Event 冒泡与阻止冒泡', (tester) async {
    await preview(tester, eventPropagation());
    await tester.tap(label('允许冒泡'));
    await tester.pumpAndSettle();
    expect(label('内层 1 次   /   外层 1 次'), findsOneWidget);
    await tester.tap(label('只改内层'));
    await tester.pumpAndSettle();
    expect(label('内层 2 次   /   外层 1 次'), findsOneWidget);
  });

  testWidgets('Event 拖到边界后外层接收剩余位移', (tester) async {
    await preview(tester, eventRelay());
    final gesture = await tester.startGesture(tester.getCenter(label('←   在这里水平拖动   →')));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(120, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(label(100), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Div && w.child is int && (w.child as int) > 0 && w.child != 100),
      findsOneWidget,
    );
  });
}
