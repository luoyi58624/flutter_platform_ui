import 'package:core_widgets/core_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('重新测量时不能用原焦点覆盖同帧的新焦点请求', (tester) async {
    final old = FocusNode();
    final next = FocusNode();
    addTearDown(old.dispose);
    addTearDown(next.dispose);
    Widget build(bool transfer) => Column(
      children: [
        Focus(
          focusNode: next,
          child: Div(style: Style(width: 10, height: 10)),
        ),
        ChildSizeBuilder(
          child: Div(
            focusNode: old,
            child: Div(style: Style(width: 20, height: 20)),
          ),
          builder: (_, child) {
            if (transfer) next.requestFocus();
            return child;
          },
        ),
      ],
    );
    await tester.pumpWidget(build(false));
    old.requestFocus();
    await tester.pump();
    expect(old.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(build(true));
    await tester.pump();
    expect(next.hasPrimaryFocus, isTrue);
  });

  testWidgets('仅测量的内容不在可见树中，显式查找隐藏节点时仍可访问', (tester) async {
    const key = ValueKey('content');
    await tester.pumpWidget(
      ChildSizeBuilder(
        child: const SizedBox(key: key, width: 20, height: 10),
        builder: (size, _) => SizedBox.fromSize(size: size),
      ),
    );
    expect(find.byKey(key), findsNothing);
    expect(find.byKey(key, skipOffstage: false), findsOneWidget);
  });

  testWidgets('只用于测量的隐藏 child 不保留焦点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build(bool show) => Div(
      style: Style(alignment: Alignment.center),
      child: ChildSizeBuilder(
        child: Div(
          focusNode: node,
          child: Div(style: Style(width: 20, height: 20)),
        ),
        builder: (_, child) => show ? child : Div(style: Style(width: 0, height: 0)),
      ),
    );
    await tester.pumpWidget(build(true));
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(build(false));
    await tester.pump();
    expect(node.hasPrimaryFocus, isFalse);
  });

  testWidgets('同帧移除外部焦点并重新测量时，不访问脱树的焦点节点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build(bool show) => Column(
      children: [
        if (show)
          Focus(
            focusNode: node,
            child: Div(style: Style(width: 10, height: 10)),
          ),
        ChildSizeBuilder(
          key: ValueKey('measure'),
          child: Div(
            style: Style(width: show ? 20 : 30, height: show ? 20 : 30),
          ),
          builder: (size, _) => Div(
            key: ValueKey('result'),
            style: Style(width: size.width, height: size.height),
          ),
        ),
      ],
    );
    await tester.pumpWidget(build(true));
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(build(false));
    expect(tester.getSize(find.byKey(ValueKey('result'))), Size.square(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('测量后继续展示同一个 child 时保留其焦点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build(double size) => Div(
      style: Style(alignment: Alignment.center),
      child: ChildSizeBuilder(
        child: Focus(
          focusNode: node,
          child: Div(
            style: Style(width: size, height: size),
          ),
        ),
        builder: (_, child) => child,
      ),
    );
    await tester.pumpWidget(build(20));
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(build(30));
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  });
}
