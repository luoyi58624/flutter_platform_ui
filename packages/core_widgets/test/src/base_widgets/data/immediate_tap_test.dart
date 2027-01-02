import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show TableEvent, TreeEvent;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((widget) => widget is Div && widget.child == value);

  Future<void> click(WidgetTester tester, Finder finder) async {
    await tester.tapAt(tester.getCenter(finder), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 70));
  }

  testWidgets('旧行延迟点击不能激活替换后的同键数据', (t) async {
    final controller = TableController(
      columns: const [.new(prop: 'name')],
      data: const [
        {'id': 1, 'name': '旧记录'},
      ],
    );
    addTearDown(controller.dispose);
    final log = <String>[];
    await t.pumpWidget(
      ElTestApp(
        home: Table(
          controller: controller,
          immediateTap: false,
          event: .new(
            onRowTap: (_) => log.add('tap'),
            onRowDoubleTap: (_) => log.add('double'),
            onRowSecondaryTap: (_, _) => log.add('secondary'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final previous = t
        .widget<Div>(
          find.byWidgetPredicate((w) => w is Div && w.event?.onSecondaryTap != null && w.event?.onDoubleTap != null),
        )
        .event!;
    controller.update(
      data: const [
        {'id': 1, 'name': '新记录'},
      ],
    );
    for (final tap in [previous.onTap!, previous.onDoubleTap!, previous.onSecondaryTap!]) {
      tap(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1));
    }
    expect(log, isEmpty);
    expect(controller.currentRowKey, isNull);
    await t.pumpAndSettle();
    await click(t, label('新记录'));
    await t.pump(const .new(milliseconds: 400));
    expect(log, ['tap']);
    expect(controller.currentRowKey, 1);
  });

  testWidgets('旧树行的右键和读屏动作不能跨数据或控制器', (t) async {
    const items = [
      TreeItem(
        value: 1,
        label: '目录',
        children: [.new(value: 2, label: '文件')],
      ),
    ];
    final first = TreeController(items: items);
    final second = TreeController(items: items);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final log = <String>[];
    Widget host(TreeController data) => ElTestApp(
      home: Tree(
        controller: data,
        event: .new(
          onNodeSecondaryTap: (_, _) => log.add('menu'),
          onNodeTap: (_) => log.add('tap'),
          onExpansionChanged: (_, _) => log.add('expand'),
        ),
      ),
    );
    await t.pumpWidget(host(first));
    await t.pumpAndSettle();
    final row = t.widget<Div>(find.byKey(const ValueKey<Object>(1)));
    final actions = row.semantics!.properties;
    void delayed() {
      actions.onTap!();
      actions.onExpand!();
      row.event!.onSecondaryTap!(.new(globalPosition: .zero, localPosition: .zero, tapCount: 1));
    }

    first.items = const [];
    delayed();
    await t.pumpWidget(host(second));
    await t.pumpAndSettle();
    delayed();
    expect(log, isEmpty);
    expect(second.selectedKey, isNull);
    expect(second.expandedKeys, isEmpty);
    t.widget<Div>(find.byKey(const ValueKey<Object>(1))).semantics!.properties.onTap!();
    expect(log, ['tap']);
  });

  for (final immediate in [false, true]) {
    testWidgets('表格首击即时模式 $immediate：双击只激活一次，单击保持原有时序', (tester) async {
      final controller = TableController(
        columns: const [TableColumn(prop: 'name', title: '标题')],
        rowKey: 'id',
        data: const [
          {'id': 1, 'name': '项目'},
        ],
      );
      addTearDown(controller.dispose);
      final log = <String>[];
      await tester.pumpWidget(
        ElTestApp(
          home: Table(
            controller: controller,
            immediateTap: immediate,
            event: TableEvent(
              onCurrentChanged: (_) => log.add('current'),
              onRowTap: (_) => log.add('tap'),
              onRowDoubleTap: (_) => log.add('double'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await click(tester, label('项目'));
      expect(log, immediate ? ['current', 'tap'] : isEmpty);
      await click(tester, label('项目'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(log, immediate ? ['current', 'tap', 'double'] : ['double']);
      expect(controller.currentRowKey, 1);
      log.clear();
      await click(tester, label('项目'));
      expect(log, immediate ? ['tap'] : isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      expect(log, ['tap']);
    });

    testWidgets('目录树首击即时模式 $immediate：第二击只展开，箭头与行互不触发', (tester) async {
      final controller = TreeController(
        items: const [
          TreeItem(
            value: 1,
            label: '项目',
            children: [TreeItem(value: 2, label: '文件')],
          ),
        ],
      );
      addTearDown(controller.dispose);
      final log = <String>[];
      await tester.pumpWidget(
        ElTestApp(
          home: Tree(
            controller: controller,
            immediateTap: immediate,
            event: TreeEvent(
              onSelected: (_) => log.add('select'),
              onNodeTap: (_) => log.add('tap'),
              onExpansionChanged: (_, expanded) => log.add('expand:$expanded'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await click(tester, label('项目'));
      expect(log, immediate ? ['select', 'tap'] : isEmpty);
      await click(tester, label('项目'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(log, immediate ? ['select', 'tap', 'expand:true'] : ['expand:true']);
      log.clear();
      final arrow = find.descendant(
        of: find.byKey(const ValueKey<Object>(1)),
        matching: find.byWidgetPredicate((w) => w is Div && w.event?.onTapDown != null),
      );
      await click(tester, arrow);
      expect(log, immediate ? ['expand:false'] : isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      expect(log, ['expand:false']);
      expect(controller.selectedKey, immediate ? 1 : isNull);
    });
  }
}
