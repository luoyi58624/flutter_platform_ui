import 'package:core_widgets/widgets.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import '../cores/div/support/semantics.dart';

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Div(
      style: const Style(alignment: .topLeft, padding: .all(24)),
      child: child,
    ),
  );

  testWidgets('只有原始点击监听的卡片仍是独立区域，语义边界排除外边距', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        Card(
          style: const Style(width: 180, height: 100, margin: .all(12)),
          event: Event(onTap: (_) => taps++),
        ),
      ),
    );
    final card = find.byType(Card);
    binding.expectContainerHit(tester, card, logicalRect: tester.getRect(card).deflate(12));
    expect(tester.getSemantics(card), isSemantics(label: '', isButton: false, hasTapAction: false));
    await tester.tap(card);
    expect(taps, 1);
  });

  testWidgets('外部焦点节点可聚焦卡片，不增加按钮语义或点击动作', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(host(Card(focusNode: node, child: '订单详情')));

    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect(
      tester.getSemantics(find.byType(Card)),
      isSemantics(label: '订单详情', isFocusable: true, isFocused: true, isButton: false, hasTapAction: false),
    );
  });

  testWidgets('卡片不合并正文和内部按钮，读屏可独立激活按钮', (tester) async {
    var copies = 0;
    await tester.pumpWidget(
      host(
        Card(
          child: Column(
            mainAxisSize: .min,
            children: [
              const Div(child: '订单详情'),
              Button(onTap: (_) => copies++, child: '复制单号'),
            ],
          ),
        ),
      ),
    );
    final card = tester.getSemantics(find.byType(Card));
    expect(card, isSemantics(label: '', isButton: false, hasTapAction: false));
    for (final label in ['订单详情', '复制单号']) {
      final child = binding.reachableNodes.singleWhere((node) => node.label == label);
      expect(binding.nodes[card.id]!.children, contains(child.id));
    }
    final button = tester.getSemantics(find.byType(Button));
    button.owner!.performAction(button.id, SemanticsAction.tap);
    expect(copies, 1);
  });
}
