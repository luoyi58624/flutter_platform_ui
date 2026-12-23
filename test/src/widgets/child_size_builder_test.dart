import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/widgets/child_size_builder.dart';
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
          child: ElView(style: ElStyle(width: 10, height: 10)),
        ),
        ElChildSizeBuilder(
          child: ElView(
            focusNode: old,
            child: ElView(style: ElStyle(width: 20, height: 20)),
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

  testWidgets('只用于测量的隐藏 child 不保留焦点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build(bool show) => ElView(
      style: ElStyle(alignment: Alignment.center),
      child: ElChildSizeBuilder(
        child: ElView(
          focusNode: node,
          child: ElView(style: ElStyle(width: 20, height: 20)),
        ),
        builder: (_, child) => show ? child : ElView(style: ElStyle(width: 0, height: 0)),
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
            child: ElView(style: ElStyle(width: 10, height: 10)),
          ),
        ElChildSizeBuilder(
          key: ValueKey('measure'),
          child: ElView(
            style: ElStyle(width: show ? 20 : 30, height: show ? 20 : 30),
          ),
          builder: (size, _) => ElView(
            key: ValueKey('result'),
            style: ElStyle(width: size.width, height: size.height),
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
    Widget build(double size) => ElView(
      style: ElStyle(alignment: Alignment.center),
      child: ElChildSizeBuilder(
        child: Focus(
          focusNode: node,
          child: ElView(
            style: ElStyle(width: size, height: size),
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
