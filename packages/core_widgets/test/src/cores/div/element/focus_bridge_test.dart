import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget root(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  );
  const ring = Color(0xff0000ff);
  Widget box(String id, FocusNode node, List<String> log, {bool disabled = false}) => Div(
    key: ValueKey(id),
    focusNode: node,
    disabled: disabled,
    style: const Style(width: 80, height: 40, onFocusVisible: Style(bgColor: ring)),
    event: Event(
      onFocus: (e) => log.add('$id+:${e.focusReason.name}'),
      onBlur: (e) => log.add('$id-:${e.focusReason.name}'),
    ),
  );
  FocusNode makeNode(String id) {
    final n = FocusNode(debugLabel: id);
    addTearDown(n.dispose);
    return n;
  }

  bool lit(WidgetTester t, String id) =>
      t.renderObject<RenderDiv>(find.byKey(ValueKey(id))).committedResolvedStyle.box.bgColor == ring;

  testWidgets('指针换焦时旧节点和新节点报告相同的来源', (t) async {
    final a = makeNode('A'), b = makeNode('B');
    final log = <String>[];
    await t.pumpWidget(root(Row(mainAxisSize: .min, children: [box('A', a, log), box('B', b, log)])));
    a.requestFocus();
    await t.pump();
    log.clear();
    await t.tap(find.byKey(const ValueKey('B')), kind: PointerDeviceKind.mouse);
    await t.pump();
    expect(log, unorderedEquals(['A-:pointer', 'B+:pointer']));
    expect(lit(t, 'B'), isFalse);
    expect(b.hasPrimaryFocus, true);
  });
  testWidgets('禁用持焦节点时只发出一次生命周期失焦', (t) async {
    final a = makeNode('A');
    final log = <String>[];
    await t.pumpWidget(root(box('A', a, log)));
    a.requestFocus();
    await t.pump();
    log.clear();
    await t.pumpWidget(root(box('A', a, log, disabled: true)));
    await t.pump();
    expect(log, ['A-:lifecycle']);
    expect(a.hasPrimaryFocus, false);
  });
  testWidgets('Flutter 原生请求没有显式来源时仍按导航键推断，松键不污染下次请求', (t) async {
    final a = makeNode('A'), b = makeNode('B');
    final log = <String>[];
    await t.pumpWidget(root(Row(mainAxisSize: .min, children: [box('A', a, log), box('B', b, log)])));
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    a.requestFocus();
    await t.pump();
    final during = lit(t, 'A');
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    b.requestFocus();
    await t.pump();
    expect(during, isTrue);
    expect(lit(t, 'B'), isFalse);
    expect(log, containsAll(['A+:keyboard', 'B+:programmatic']));
    expect(b.hasPrimaryFocus, true);
  });
  for (final outer in [false, true]) {
    testWidgets('外层 focusWithin=$outer 时都要遵守 ExcludeFocus', (t) async {
      final a = makeNode('A');
      final child = ExcludeFocus(child: box('A', a, <String>[]));
      await t.pumpWidget(
        root(
          outer
              ? Div(
                  style: const Style(onFocusWithin: Style(bgColor: ring)),
                  child: child,
                )
              : child,
        ),
      );
      await t.pump();
      a.requestFocus();
      await t.pump();
      expect(a.canRequestFocus, isFalse);
      expect(a.hasPrimaryFocus, isFalse);
    });
  }

  for (final native in [true, false]) {
    testWidgets('后代切换时父节点同步 focusWithin，原生 Focus=$native', (t) async {
      final a = makeNode('A'), child = makeNode('child');
      final content = native
          ? Focus(focusNode: child, child: const SizedBox(width: 80, height: 40))
          : box('child', child, <String>[]);
      await t.pumpWidget(
        root(
          Div(
            focusNode: a,
            style: const Style(onFocusWithin: Style(bgColor: ring)),
            child: content,
          ),
        ),
      );
      child.requestFocus();
      await t.pump();
      expect(a.hasFocus, isTrue);
      expect(child.ancestors, contains(a));
      expect(t.renderObject<RenderDiv>(find.byType(Div).first).committedResolvedStyle.box.bgColor, ring);
      expect(child.hasPrimaryFocus, true);
    });
  }
  testWidgets('动态增减焦点来源时保留现有 Widget 子树与原生焦点', (t) async {
    final outer = makeNode('outer'), child = makeNode('inner');
    const key = ValueKey('inner');
    Widget tree(FocusNode? node) => root(
      Div(
        focusNode: node,
        style: node == null ? null : const Style(onFocusWithin: Style(bgColor: ring)),
        child: Focus(key: key, focusNode: child, child: const SizedBox.square(dimension: 32)),
      ),
    );
    await t.pumpWidget(tree(null));
    final state = t.state(find.byKey(key));
    child.requestFocus();
    await t.pump();
    for (final node in [outer, null]) {
      await t.pumpWidget(tree(node));
      await t.pump();
      expect(t.state(find.byKey(key)), same(state));
      expect(child.hasPrimaryFocus, isTrue);
      expect(child.ancestors.contains(outer), node != null);
      final color = t.renderObject<RenderDiv>(find.byType(Div)).committedResolvedStyle.box.bgColor;
      expect(color == ring, node != null);
    }
  });

  testWidgets('连续 Div 不加中间层，复用子声明也能增减外层焦点', (t) async {
    final outer = makeNode('outer'), inner = makeNode('inner');
    const key = ValueKey('focus');
    final branch = Div(
      child: Div(
        child: Focus(key: key, focusNode: inner, child: const SizedBox.square(dimension: 32)),
      ),
    );
    Widget tree(FocusNode? node, {bool disabled = false}) =>
        root(Div(focusNode: node, disabled: disabled, child: branch));
    await t.pumpWidget(tree(null));
    final state = t.state(find.byKey(key));
    inner.requestFocus();
    await t.pump();
    for (final node in [outer, null, outer]) {
      await t.pumpWidget(tree(node));
      await t.pump();
      expect(t.state(find.byKey(key)), same(state));
      expect(inner.hasPrimaryFocus, isTrue);
      expect(inner.ancestors.contains(outer), node != null);
    }
    await t.pumpWidget(tree(outer, disabled: true));
    await t.pump();
    expect(inner.canRequestFocus, isFalse);
    await t.pumpWidget(tree(outer));
    await t.pump();
    expect(inner.canRequestFocus, isTrue);
  });

  testWidgets('中间原生 FocusScope 是实际遍历边界，父 Div 仍然拥有子树焦点', (t) async {
    final a = makeNode('A'), b = makeNode('B');
    final scope = FocusScopeNode();
    addTearDown(scope.dispose);
    await t.pumpWidget(
      root(
        Div(
          focusNode: a,
          child: FocusScope(node: scope, child: box('B', b, [])),
        ),
      ),
    );
    b.requestFocus();
    await t.pump();
    expect(b.enclosingScope, same(scope));
    expect(scope.hasFocus, isTrue);
    expect(a.hasFocus, isTrue);
  });
}
