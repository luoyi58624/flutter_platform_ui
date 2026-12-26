import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

// 不安装 Localizations，验证基础表格能直接作为视图使用。

Widget _host(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(320, 240)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: TestFrame(
      child: TestBox(
        width: 320,
        height: 240,
        child: Div(style: const Style(fontSize: 14), child: child),
      ),
    ),
  ),
);

// 表格控件不再携带内置语义文案，按可见标题与交互特征定位。
Finder _text(String text) => find.byWidgetPredicate((widget) => widget is Div && widget.child == text);

Finder get _rowResizeHandles =>
    find.byWidgetPredicate((widget) => widget is Div && widget.style?.cursor == SystemMouseCursors.resizeRow);

/// 只有选择列时，按钮自上而下依次是表头全选框和各行选择框。
List<Offset> _checkboxCenters(WidgetTester tester) {
  final buttons = find.byWidgetPredicate((widget) => widget is Div && widget.semantics?.properties.button == true);
  return [for (var i = 0; i < buttons.evaluate().length; i++) tester.getCenter(buttons.at(i))]
    ..sort((a, b) => a.dy.compareTo(b.dy));
}

void main() {
  final icons = PlatformIcons.current;
  final tableIcons = (
    check: icons.check,
    remove: icons.remove,
    expand: icons.tableExpand,
    ascending: icons.sortAscending,
    descending: icons.sortDescending,
  );
  testWidgets('展开列和升降序标记使用当前平台的图标', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1, 'name': 'Alice'},
      ],
      columns: const [
        TableColumn(type: TableColumnType.expanded),
        TableColumn(title: 'Name', prop: 'name', sort: true),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, icons: tableIcons)));
    expect(find.byWidget(icons.tableExpand as Icon), findsOneWidget);
    for (final indicator in [icons.sortAscending, icons.sortDescending]) {
      await tester.tapAt(tester.getCenter(_text('Name')));
      await tester.pump();
      expect(find.byWidget(indicator as Icon), findsOneWidget);
    }
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  });

  testWidgets('表头排序和行高拖动保留原表格行为，无需国际化宿主', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      rowResizable: true,
      data: const [
        {'id': 1, 'name': 'Bob'},
        {'id': 2, 'name': 'Alice'},
      ],
      columns: const [
        TableColumn(type: TableColumnType.index),
        TableColumn(title: 'Name', prop: 'name', sort: true),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, icons: tableIcons)));
    expect(Localizations.maybeLocaleOf(tester.element(find.byType(Table))), isNull);
    await tester.tapAt(tester.getCenter(_text('Name')));
    await tester.pump();
    expect(controller.sortedRows(controller.data).first['name'], 'Alice');
    final handle = _rowResizeHandles.first;
    final gesture = await tester.startGesture(tester.getCenter(handle), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(controller.rowHeights.values, contains(greaterThan(40)));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  }, timeout: Timeout(Duration(seconds: 1)));

  testWidgets('表格选择框通过 Enter 首按和空格松开切换，长按不重复切换', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1},
      ],
      columns: const [TableColumn(type: TableColumnType.checkbox)],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, icons: tableIcons)));
    await tester.tapAt(_checkboxCenters(tester).last, kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(controller.selectedRowKeys, {1});
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRowKeys, {1});
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  }, timeout: Timeout(Duration(seconds: 1)));

  testWidgets('选择列的全选和单选可在无国际化作用域下使用', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1},
        {'id': 2},
      ],
      columns: const [TableColumn(type: TableColumnType.checkbox)],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, icons: tableIcons)));
    final checkboxes = _checkboxCenters(tester);
    expect(checkboxes, hasLength(3));
    await tester.tapAt(checkboxes[0]);
    await tester.pump();
    expect(controller.selectedRowKeys, {1, 2});
    await tester.tapAt(checkboxes[1]);
    await tester.pump();
    expect(controller.selectedRowKeys, {2});
    expect(find.byWidget(icons.check as Icon), findsOneWidget);
    expect(find.byWidget(icons.remove as Icon), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  }, timeout: Timeout(Duration(seconds: 1)));
}
