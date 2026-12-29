import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent;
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
  final buttons = find.byWidgetPredicate((widget) => widget is Div && widget.semantics?.properties.checked != null);
  return [for (var i = 0; i < buttons.evaluate().length; i++) tester.getCenter(buttons.at(i))]
    ..sort((a, b) => a.dy.compareTo(b.dy));
}

class _ParentPainter extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) => paints++;

  @override
  bool shouldRepaint(_ParentPainter oldDelegate) => false;
}

void main() {
  testWidgets('鼠标在固定表头上滚动正文，表头悬停不中断', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      columns: const [.new(title: '名称', prop: 'id', width: 200)],
      data: [
        for (var i = 0; i < 50; i++) {'id': i},
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          style: const .new(
            headerCell: .new(onHover: .new(bgColor: .new(0xffd9ebf9))),
          ),
        ),
      ),
    );
    final header = tester.element<DivElement>(_text('名称'));
    final point = tester.getCenter(_text('名称'));
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: point);
    await tester.pump();
    expect(header.hovered, isTrue);
    await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: const .new(0, 120)));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 64));
    expect(tester.state<ScrollState>(find.byType(Scroll)).offset, greaterThan(0));
    expect(header.hovered, isTrue);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('表格纵向平移和换行不重绘视口外的内容', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      columns: const [.new(title: '名称', prop: 'name', width: 200)],
      data: [
        for (var i = 0; i < 100; i++) {'id': i, 'name': '第 $i 行'},
      ],
    );
    addTearDown(controller.dispose);
    final parent = _ParentPainter();
    await tester.pumpWidget(
      _host(
        CustomPaint(
          painter: parent,
          child: Table(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = parent.paints;
    expect(before, greaterThan(0));
    final vertical = tester.state<ScrollState>(find.byType(Scroll));
    final start = tester.getTopLeft(_text('第 1 行'));
    vertical.jumpTo(3);
    await tester.pump();
    expect(tester.getTopLeft(_text('第 1 行')), start - const .new(0, 3));
    expect(parent.paints, before);
    vertical.jumpTo(vertical.maxScrollExtent);
    await tester.pump();
    expect(_text('第 99 行'), findsOneWidget);
    expect(parent.paints, before);
  });

  testWidgets('千列分组表头只挂载固定列和当前窗口，跨整组平移后列标题与单元格仍对齐', (tester) async {
    final built = <int>{};
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 2000; i++) {'id': i},
      ],
      columns: [
        const .new(key: 'start', title: '左', prop: 'id', fixed: .left, width: 60),
        for (var group = 0; group < 100; group++)
          .new(
            key: 'G$group',
            title: '组 $group',
            children: [
              for (var m = 0; m < 10; m++)
                .new(
                  key: group * 10 + m,
                  title: '列 ${group * 10 + m}',
                  width: 100,
                  slotBuilder: (context, cell) {
                    final column = group * 10 + m;
                    built.add(column);
                    return '值 $column';
                  },
                ),
            ],
          ),
        const .new(key: 'end', title: '右', prop: 'id', fixed: .right, width: 60),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, style: const .new(height: 240, rowHeight: 40))));
    await tester.pumpAndSettle();
    final axes = tester.state<ScrollState>(find.byType(Scroll));
    expect(built, {0, 1});
    final left = tester.getTopLeft(_text('左'));
    final right = tester.getTopLeft(_text('右'));
    built.clear();
    await axes.scrollTo(x: 49950);
    await tester.pumpAndSettle();
    expect(built, {499, 500, 501});
    expect(_text('组 49'), findsOneWidget);
    expect(_text('组 50'), findsOneWidget);
    expect(_text('组 51'), findsNothing);
    expect(_text('列 500').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(_text('左')), left);
    expect(tester.getTopLeft(_text('右')), right);
    built.clear();
    axes.jumpTo(40000);
    await tester.pumpAndSettle();
    expect(axes.offset2D, const Offset(49950, 40000));
    expect(built, {499, 500, 501});
    expect(tester.getTopLeft(_text('值 500').hitTestable().first).dx, tester.getTopLeft(_text('列 500')).dx);
    expect(tester.getTopLeft(_text('左')), left);
    expect(tester.getTopLeft(_text('右')), right);
  });

  testWidgets('滚动至末端后筛选及收窄列，双轴在同一帧完成偏移修正并派发新范围', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 100; i++) {'id': i},
      ],
      columns: const [TableColumn(key: 'name', prop: 'id', title: '序号', width: 620)],
    );
    addTearDown(controller.dispose);
    final ranges = <Axis, double>{};
    await tester.pumpWidget(
      _host(
        ScrollObserver(
          onDimensions: (state, axis) => ranges[axis] = state.dimensionsOf(axis)!.max,
          child: Table(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    final maxX = scroll.dimensionsOf(.horizontal)!.max;
    final maxY = scroll.dimensionsOf(.vertical)!.max;
    expect(maxX, greaterThan(0));
    expect(maxY, greaterThan(0));
    await scroll.scrollTo(x: maxX, y: maxY);
    await tester.pumpAndSettle();
    expect(scroll.offset2D, Offset(maxX, maxY));
    ranges.clear();
    controller.data = const [
      {'id': 1},
    ];
    controller.setColumnWidth('name', 100);
    await tester.pump();
    expect(scroll.offset2D, Offset.zero);
    await tester.pumpAndSettle();
    expect(scroll.offset2D, Offset.zero);
    expect(ranges, {Axis.horizontal: 0.0, Axis.vertical: 0.0});
  });

  testWidgets('表头、固定行和合计不随正文纵移，固定列不横移，两条轨道只占数据区', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 20; i++) {'id': i, 'left': 'L$i', 'middle': 'M$i', 'right': 'R$i'},
      ],
      columns: const [
        .new(title: '左', prop: 'left', width: 60, fixed: .left),
        .new(title: '中', prop: 'middle', width: 420),
        .new(title: '右', prop: 'right', width: 60, fixed: .right),
      ],
      pinnedRowKeys: const [0],
      summaryBuilder: (_, cell) => '合计${cell.columnIndex}',
    );
    addTearDown(controller.dispose);
    final taps = <Object?>[];
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          style: const .new(height: 240, rowHeight: 40, headerHeight: 40),
          event: .new(onCellTap: (cell) => taps.add(cell.value)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<ScrollState>(find.byType(Scroll));
    // 三条固定行各占 40；只有余下 120 像素用于显示 19 条正文。
    expect(state.viewportDimension, 120);
    expect(state.maxScrollExtent, 19 * 40 - 120);
    expect(state.dimensionsOf(.horizontal)!.max, 220);
    final table = tester.getRect(find.byType(Table));
    final body = Rect.fromLTWH(table.left, table.top + 80, table.width, 120);
    final tracks = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);
    expect(tracks, findsNWidgets(2));
    expect(tester.getRect(tracks.first), body);
    expect(tester.getRect(tracks.last), body);

    Offset point(String label) => tester.getTopLeft(_text(label));
    final fixed = [
      for (final label in ['中', 'M0', '合计1']) point(label),
    ];
    final left = point('L2'), middle = point('M2'), right = point('R2');
    await state.scrollTo(x: 64, y: 40);
    await tester.pumpAndSettle();
    expect([point('中'), point('M0'), point('合计1')], [for (final p in fixed) p - const .new(64, 0)]);
    expect(point('L2'), left - const .new(0, 40));
    expect(point('R2'), right - const .new(0, 40));
    expect(point('M2'), middle - const .new(64, 40));
    for (final label in ['L2', 'M2', 'R2']) {
      await tester.tapAt(tester.getCenter(_text(label)));
      await tester.pump();
    }
    expect(taps, ['L2', 'M2', 'R2']);

    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: body.center);
    final horizontal = body.bottomRight - const .new(36, 3);
    await mouse.moveTo(horizontal);
    await tester.pumpAndSettle();
    await mouse.down(horizontal);
    await mouse.up();
    await tester.pumpAndSettle();
    final x = state.offset2D.dx;
    expect(x, greaterThan(64));
    expect(state.offset, 40);
    // 横轨操作结束时竖轨可能已淡出。实际鼠标先移入唤醒，透明轨道不能抢正文点击。
    final vertical = body.bottomRight - const .new(3, 30);
    await mouse.moveTo(vertical);
    await tester.pumpAndSettle();
    final rail = tester.widget<CustomPaint>(tracks.last).foregroundPainter! as ScrollbarPainter;
    expect(rail.hitTest(vertical - body.topLeft), isTrue);
    await mouse.down(vertical);
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(state.offset2D.dx, x);
    expect(state.offset, greaterThan(40));
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('空表仍能横滚超宽表头，增删数据只改变对应方向的行程', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      columns: const [.new(key: 'wide', title: '宽列', prop: 'id', width: 620)],
      emptyBuilder: (_, _) => '暂无记录',
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, style: const .new(height: 240))));
    await tester.pumpAndSettle();
    final state = tester.state<ScrollState>(find.byType(Scroll));
    expect(_text('暂无记录'), findsOneWidget);
    expect(state.dimensionsOf(.horizontal)!.max, 300);
    expect(state.maxScrollExtent, 0);
    final header = tester.getTopLeft(_text('宽列'));
    await state.scrollTo(x: 100);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_text('宽列')), header - const .new(100, 0));
    controller.data = [
      for (var i = 0; i < 30; i++) {'id': i},
    ];
    await tester.pumpAndSettle();
    expect(_text('暂无记录'), findsNothing);
    state.jumpTo(400);
    await tester.pumpAndSettle();
    expect(state.offset2D, const Offset(100, 400));
    controller.data = const [];
    await tester.pumpAndSettle();
    expect(_text('暂无记录'), findsOneWidget);
    expect(state.offset2D, const Offset(100, 0));
    expect(state.maxScrollExtent, 0);
    controller.setColumnWidth('wide', 200);
    await tester.pumpAndSettle();
    expect(state.offset2D, Offset.zero);
    expect(state.dimensionsOf(.horizontal)!.max, 0);
    expect(tester.getTopLeft(_text('宽列')), header);
  });

  testWidgets('按键远跳计入未挂载行的预置高度，可见行变高后更新行程而不遍历千行', (tester) async {
    final built = <Object>{};
    final controller = TableController(
      rowKey: 'id',
      rowHeights: const {450: 80, 899: 60},
      data: [
        for (var i = 0; i < 1000; i++) {'id': i},
      ],
      columns: [
        .new(
          prop: 'id',
          title: '编号',
          slotBuilder: (_, cell) {
            built.add(cell.rowKey);
            return '行${cell.rowKey}';
          },
        ),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller, style: const .new(height: 240, rowHeight: 40))));
    await tester.pumpAndSettle();
    final state = tester.state<ScrollState>(find.byType(Scroll));
    final first = tester.getTopLeft(_text('行0'));
    expect(state.maxScrollExtent, 1000 * 40 + 60 - 200);
    final reveal = controller.scrollTo(900);
    await tester.pumpAndSettle();
    expect(await reveal, isTrue);
    expect(state.offset, 900 * 40 + 60);
    expect(tester.getTopLeft(_text('行900')), first);
    controller.setRowHeight(900, 68);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_text('行900')), first);
    expect(tester.getTopLeft(_text('行901')), first + const .new(0, 68));
    expect(state.maxScrollExtent, 1000 * 40 + 60 + 28 - 200);
    expect(built, isNot(contains(450)));
    expect(built.length, lessThan(50));
  });

  final icons = PlatformIcons.current;
  final tableIcons = (
    check: icons.check,
    remove: icons.remove,
    expand: icons.tableExpand,
    ascending: icons.sortAscending,
    descending: icons.sortDescending,
  );
  test('选择聚合按当前页的稳定行键维护，旧行副本和跨页选择不污染表头', () {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1, 'locked': true},
        {'id': 2},
      ],
    );
    addTearDown(controller.dispose);
    var visits = 0;
    bool selectable(TableRow row) {
      visits++;
      return row['locked'] != true;
    }

    TableSelectionState read() => controller.selectionState(where: selectable);

    expect(read(), TableSelectionState.none);
    controller.select({'id': 3});
    controller.select({'id': 1});
    expect(read(), TableSelectionState.none);
    controller.select({'id': 2, 'locked': true});
    expect(read(), TableSelectionState.all);
    expect(visits, 4);
    controller.toggleAllSelection(where: selectable);
    expect(controller.selectedRowKeys, {1, 3});
    expect(read(), TableSelectionState.none);
    controller.data = const [
      {'id': 3},
      {'id': 2},
    ];
    expect(read(), TableSelectionState.partial);
    controller.columns = const [TableColumn(prop: 'id')];
    final previous = visits;
    controller.select(controller.data.last);
    expect(visits, previous, reason: '替换列后旧选择条件不再常驻');
  });

  test('万行表替换少量选择只检查本页新键，不再逐行重算表头', () {
    var visits = 0;
    bool allowed(TableRow row) {
      visits++;
      return row['locked'] != true;
    }

    final controller = TableController(
      data: [
        for (var i = 0; i < 10000; i++) {'id': i, 'locked': i != 2 && i != 5},
      ],
      columns: [TableColumn(type: .checkbox, selectable: allowed)],
    );
    addTearDown(controller.dispose);
    TableSelectionState read() => controller.selectionState(where: allowed);
    expect(read(), TableSelectionState.none);
    expect(controller.selectionState(), TableSelectionState.none);
    expect(visits, 10000);
    visits = 0;
    var temporaryVisits = 0;
    controller.selectionState(
      where: (_) {
        temporaryVisits++;
        return true;
      },
    );
    final seen = <TableSelectionState>[];
    controller.addListener(() => seen.add(read()));
    controller.selectedRowKeys = [3, 3, 10001];
    expect(controller.selectionState(), TableSelectionState.partial);
    controller.selectedRows = const [
      {'id': 2, 'locked': true},
      {'id': 5},
    ];
    expect(controller.selectedRows, [controller.data[2], controller.data[5]]);
    controller.selectedRowKeys = [5, 2];
    controller.selectedRowKeys = [2];
    controller.toggleSelection(controller.data[5]);
    controller.clearSelection();
    expect(seen, [
      TableSelectionState.none,
      TableSelectionState.all,
      TableSelectionState.partial,
      TableSelectionState.all,
      TableSelectionState.none,
    ]);
    expect(temporaryVisits, 10000, reason: '不能留住本次查询临时传入的条件');
    expect(visits, 5, reason: '锁定、跨页和重复键按当前数据快照处理，单行更新仍为增量');

    // 大范围替换不需要为每个键单独查索引。
    controller.selectedRowKeys = List.generate(10000, (i) => i);
    expect(controller.selectionState(), TableSelectionState.all);
    expect(read(), TableSelectionState.all);
    controller.selectedRowKeys = [12000];
    expect(controller.selectionState(), TableSelectionState.none);
    expect(read(), TableSelectionState.none);
  });

  testWidgets('内置控件列不受普通内边距挤压，勾选的禁用、混合和全选状态可读', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1},
        {'id': 2},
        {'id': 3},
      ],
      columns: [
        TableColumn(type: .checkbox, selectable: (row) => row['id'] != 3),
        TableColumn(type: .expanded, slotBuilder: (_, _) => '详情'),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          icons: tableIcons,
          style: const TableStyle(
            controlHitSize: 40,
            cellPadding: EdgeInsets.symmetric(horizontal: 18),
            expand: Style(width: 40, height: 40, alignment: .center),
          ),
        ),
      ),
    );
    final checks = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.checked != null);
    final arrows = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.expanded != null);
    expect(checks, findsNWidgets(4));
    for (final target in [checks.first, checks.last, arrows.first]) {
      expect(tester.getSize(target), const Size.square(40));
    }
    final disabled = find.byWidgetPredicate(
      (w) => w is Div && w.semantics?.properties.checked != null && w.semantics?.properties.enabled == false,
    );
    expect(tester.widget<Div>(disabled).semantics!.properties.onTap, isNull);
    final centers = _checkboxCenters(tester);
    await tester.tapAt(centers.last);
    await tester.pump();
    expect(controller.selectedRowKeys, isEmpty);
    await tester.tapAt(centers[1] + const Offset(16, 0));
    await tester.pump();
    expect(controller.selectedRowKeys, {1});
    final mixed = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.mixed == true);
    expect(tester.getCenter(mixed), centers.first);
    tester.widget<Div>(mixed).semantics!.properties.onTap!();
    await tester.pump();
    expect(controller.selectedRowKeys, {1, 2});
    expect(mixed, findsNothing);
    expect(find.byWidget(icons.check as Icon), findsNWidgets(3));
    await tester.tapAt(tester.getCenter(arrows.first));
    await tester.pumpAndSettle();
    expect(_text('详情'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.expanded == true), findsOneWidget);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  });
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
