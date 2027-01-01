import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show TreeEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  Finder row(Object value) => find.byKey(ValueKey<Object>(value));
  testWidgets('自然排版、自定义编辑器不进入截断提示；重新定位时仅现有标签可打开', (tester) async {
    const name = 'deployment_manifest_production_2026.json';
    final focus = FocusNode();
    final data = TreeController(
      focusNode: focus,
      items: const [
        TreeItem(value: 1, label: name),
        TreeItem(value: 2, label: name, semanticLabel: '正在编辑'),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      data.dispose();
      focus.dispose();
    });
    final hints = <String>[];
    final saved = Components.instance;
    addTearDown(() => Components.instance = saved);
    Components.instance = _PreviewTreeComponents(hints);
    Widget page({bool fit = false}) => ElTestApp(
      home: Center(
        child: SizedBox(
          width: 200,
          child: Tree(
            controller: data,
            style: TreeStyle(row: Style(textOverflow: fit ? .ellipsis : null)),
            builder: (_, item) => item.value == 2 ? const SizedBox(width: 80) : null,
          ),
        ),
      ),
    );
    Future<void> move(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(page());
    focus.requestFocus();
    await tester.pump();
    await move(LogicalKeyboardKey.home);
    expect(hints, isEmpty);
    final editor = tester.element(row(2));
    await tester.pumpWidget(page(fit: true));
    expect(tester.element(row(2)), same(editor), reason: '切换省略策略不会导致业务行重挂载');
    await move(LogicalKeyboardKey.end);
    expect(data.selectedKey, 2);
    expect(hints, isEmpty);
    await move(LogicalKeyboardKey.home);
    expect(hints, [name]);
    expect(tester.state<PopupState>(find.byType(Popup)).isOpen, isTrue);
    data.items = const [TreeItem(value: 1, label: 'new')];
    await tester.pumpAndSettle();
    expect(find.byType(Popup), findsNothing);
    expect(data.selectedKey, 1);
    expect(tester.getSemantics(row(1)).getSemanticsData().label, 'new');
  });

  testWidgets('节点读屏读取文字/数字或显式标签，禁用项不能点击、展开或作为键盘目标', (tester) async {
    final focus = FocusNode();
    final data = TreeController(
      items: [
        TreeItem(value: 'first', label: 'First', disabled: true),
        TreeItem(value: 'a', label: 'Alpha'),
        TreeItem(
          value: 'b',
          label: 'Disabled',
          disabled: true,
          children: [TreeItem(value: 'child', label: 'Child')],
        ),
        TreeItem(value: 'c', label: 42),
        TreeItem(value: 'custom', label: SizedBox(width: 20), semanticLabel: '自定义节点'),
        TreeItem(value: 'last', label: 'Last', disabled: true),
      ],
    )..focusNode = focus;
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
      focus.dispose();
    });
    var selected = 0, expanded = 0, taps = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 240,
            child: Tree(
              controller: data,
              expandOnTap: true,
              event: TreeEvent(
                onSelected: (_) => selected++,
                onExpansionChanged: (_, _) => expanded++,
                onNodeTap: (_) => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    final disabled = tester.widget<Div>(row('b')).semantics!.properties;
    expect(disabled.label, 'Disabled');
    expect(disabled.enabled, false);
    expect(disabled.onTap, isNull);
    expect(disabled.onExpand, isNull);
    expect(tester.widget<Div>(row('c')).semantics!.properties.label, '42');
    expect(tester.widget<Div>(row('custom')).semantics!.properties.label, '自定义节点');
    await tester.tapAt(tester.getCenter(row('b')));
    await tester.pumpAndSettle();
    expect((selected, expanded, taps), (0, 0, 0));
    expect(data.expandedKeys, isEmpty);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(data.selectedKey, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(data.selectedKey, 'c');
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(data.selectedKey, 'custom');
    data.selectedKey = 'b';
    data.expand('b');
    await tester.pumpAndSettle();
    expect(data.selectedKey, 'b');
    expect(data.expandedKeys, {'b'});
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect((expanded, taps), (0, 0));
    expect(tester.takeException(), isNull);
  });
}

class const _PreviewTreeComponents(final List<String> hints) extends Components {
  @override
  TreeState createTreeState() => _PreviewTree(hints);
}

class _PreviewTree(final List<String> hints) extends TreeState {
  @override
  Widget Function(GlobalKey<PopupState>, String, Widget) get labelTooltip => (key, text, child) {
    hints.add(text);
    return Popup(
      key: key,
      builder: (_) => Div(child: text),
      child: child,
    );
  };
}
