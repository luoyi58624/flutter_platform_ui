import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show TreeEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  Finder row(Object value) => find.byKey(ValueKey<Object>(value));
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
