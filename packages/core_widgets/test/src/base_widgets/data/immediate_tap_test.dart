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
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
      );
      await click(tester, arrow);
      expect(log, immediate ? ['expand:false'] : isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      expect(log, ['expand:false']);
      expect(controller.selectedKey, immediate ? 1 : isNull);
    });
  }
}
