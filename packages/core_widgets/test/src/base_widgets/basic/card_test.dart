import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/semantics.dart';

void main() {
  final binding = ElSemanticsTestBinding();
  final buttonSurface = find.descendant(
    of: find.byType(Button),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
  );
  setUp(binding.resetSemanticsRecords);

  Widget host(Widget child) => App(
    child: Directionality(
      textDirection: .ltr,
      child: Div(
        style: const Style(alignment: .topLeft, padding: .all(24)),
        child: child,
      ),
    ),
  );

  testWidgets('默认卡片带底色和留白，显式样式不补默认背景、内边距或选中反馈', (tester) async {
    const child = SizedBox(width: 80, height: 20);
    final card = find.byType(Card);
    Color? background() => tester.renderObject<RenderDiv>(card).committedResolvedStyle.box.bgColor;
    await tester.pumpWidget(host(const Card(child: child)));
    expect(background(), const Color(0xffffffff));
    expect(tester.getSize(card).width, greaterThan(80));

    await tester.pumpWidget(host(const Card(style: .new(fontSize: 16), selected: true, child: child)));
    expect(background(), isNull);
    expect(tester.getSize(card), const Size(80, 20));
  });

  testWidgets('常量卡片的区域名称不覆盖正文，同名文本不重复朗读', (tester) async {
    await tester.pumpWidget(host(const Card(semanticLabel: '订单状态', child: '待发货')));
    final card = tester.getSemantics(find.byType(Card));
    expect(card, isSemantics(label: '订单状态', hasSelectedState: false, hasEnabledState: false));
    final body = binding.reachableNodes.singleWhere((node) => node.label == '待发货');
    expect(binding.nodes[card.id]!.children, contains(body.id));

    await tester.pumpWidget(host(const Card(semanticLabel: '订单状态', child: '订单状态')));
    expect(binding.reachableNodes.where((node) => node.label == '订单状态'), hasLength(1));
  });

  testWidgets('监听内容在文本和控件间切换时，区域名称和正文语义始终分开', (tester) async {
    final content = ValueNotifier<Object?>('待发货');
    addTearDown(content.dispose);
    await tester.pumpWidget(host(Card(semanticLabel: '订单状态', child: content)));
    expect(tester.getSemantics(find.byType(Card)).label, '订单状态');
    expect(binding.reachableNodes.where((node) => node.label == '待发货'), hasLength(1));

    content.value = Button(onTap: (_) {}, child: '查看物流');
    await tester.pump();
    expect(tester.getSemantics(buttonSurface).label, '查看物流');

    content.value = '已签收';
    await tester.pump();
    expect(tester.getSemantics(find.byType(Card)).label, '订单状态');
    expect(binding.reachableNodes.where((node) => node.label == '已签收'), hasLength(1));
    expect(find.byType(Button), findsNothing);
  });

  testWidgets('普通、未选中、选中三种声明同步样式和语义，不添加点击动作', (tester) async {
    const base = Color(0xffaaaaaa);
    const active = Color(0xff3399ff);
    const style = Style(
      bgColor: base,
      onSelected: Style(bgColor: active),
    );
    final card = find.byType(Card);
    for (final selected in <bool?>[null, false, true, null]) {
      await tester.pumpWidget(host(Card(style: style, selected: selected, child: '地址')));
      expect(tester.renderObject<RenderDiv>(card).committedResolvedStyle.box.bgColor, selected == true ? active : base);
      expect(
        tester.getSemantics(card),
        isSemantics(
          hasSelectedState: selected != null,
          isSelected: selected == true,
          isButton: false,
          hasTapAction: false,
        ),
      );
    }
  });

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

  testWidgets('禁用时释放自动焦点，恢复后外部焦点节点仍可用', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Future<void> show(bool disabled) async {
      await tester.pumpWidget(host(Card(autofocus: true, focusNode: node, disabled: disabled, child: '订单详情')));
      await tester.pumpAndSettle();
    }

    await show(false);
    expect(node.hasPrimaryFocus, isTrue);
    await show(true);
    expect(node.hasFocus, isFalse);
    expect(node.canRequestFocus, isFalse);
    await show(false);
    expect(node.canRequestFocus, isTrue);
  });

  testWidgets('卡片自身无焦点时禁用也阻止内部按钮交互，恢复后保留原按钮', (tester) async {
    final buttonNode = FocusNode();
    addTearDown(buttonNode.dispose);
    var taps = 0;
    final button = find.byType(Button);
    Future<void> show(bool disabled) async {
      await tester.pumpWidget(
        host(
          Card(
            disabled: disabled,
            selected: true,
            semanticLabel: '订单操作',
            child: Button(focusNode: buttonNode, onTap: (_) => taps++, child: '复制单号'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(false);
    final element = tester.element(button);
    buttonNode.requestFocus();
    await tester.pump();
    expect(buttonNode.hasPrimaryFocus, isTrue);
    await show(true);
    expect(buttonNode.hasFocus, isFalse);
    expect(
      tester.getSemantics(find.byType(Card)),
      isSemantics(label: '订单操作', hasEnabledState: true, isEnabled: false, isSelected: true, isButton: false),
    );
    expect(tester.getSemantics(buttonSurface), isSemantics(label: '复制单号', hasTapAction: false));
    buttonNode.requestFocus();
    await tester.pump();
    expect(buttonNode.hasPrimaryFocus, isFalse);
    await tester.tapAt(tester.getCenter(button));
    expect(taps, 0);

    await show(false);
    expect(tester.element(button), same(element));
    expect(tester.getSemantics(find.byType(Card)), isSemantics(hasEnabledState: true, isEnabled: true));
    expect(buttonNode.canRequestFocus, isTrue);
    expect(tester.getSemantics(buttonSurface), isSemantics(label: '复制单号', hasTapAction: true));
    await tester.tap(button);
    expect(taps, 1);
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
    final button = tester.getSemantics(buttonSurface);
    button.owner!.performAction(button.id, SemanticsAction.tap);
    expect(copies, 1);
  });
}
