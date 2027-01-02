import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/rendering.dart' show Layer, OffsetLayer;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../../cores/div/support/semantics.dart' show expectSemanticsRect, globalSemanticsRect, physicalSemanticsRect;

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
  test('多级换序按原始身份一次提交，隐藏、固定和移动不会改写旧快照', () {
    final table = TableController(
      columns: const [
        .new(
          key: 'a',
          children: [
            .new(key: 'a1'),
            .new(
              key: 'a2',
              children: [
                .new(key: 'x'),
                .new(key: 'y'),
              ],
            ),
          ],
        ),
        .new(key: 'b'),
      ],
    );
    addTearDown(table.dispose);
    var changes = 0;
    table.addListener(() => changes++);
    final original = table.columns;
    const request = ['b', 'a/a2', 'a/a2/y', 'y', 'missing'];
    expect(table.setColumnOrder(request), isTrue);
    expect(table.setColumnOrder(request), isFalse);
    expect(changes, 1);
    expect(table.visibleColumns.map((c) => c.key), ['b', 'y', 'x', 'a1']);
    expect(table.setColumnFixed('a/a2', .left), isFalse);
    expect(table.setColumnFixed('a/a2/y', .left), isTrue);
    expect(table.moveColumnTo('x', 0), isTrue);
    expect(table.toggleColumnVisible('a/a2/x'), isTrue);
    expect(table.visibleColumns[1].fixed, TableColumnFixed.left);
    expect(table.columnVisibility['x'], isFalse);
    expect(original.first.children.last.children.last.fixed, isNull);
    expect(original.first.children.last.children.first.visible, isTrue);
    expect(() => table.columns.last.children.clear(), throwsUnsupportedError);
  });

  test('批量更新先验证行列尺寸和重复列键，失败不产生半份数据或通知', () {
    final table = TableController(
      columns: const [.new(prop: 'before')],
      data: const [
        {'id': 1},
      ],
    );
    addTearDown(table.dispose);
    var changes = 0;
    table.addListener(() => changes++);
    const next = [
      {'id': 2},
    ];
    const cols = [TableColumn(prop: 'after')];
    expect(() => table.update(data: next, columns: cols, columnWidths: const {'after': 0}), throwsArgumentError);
    expect(() => table.update(data: next, columns: cols, rowHeights: const {2: -1}), throwsArgumentError);
    expect(
      () => table.update(
        data: next,
        columns: const [
          .new(key: 'same'),
          .new(key: 'same'),
        ],
      ),
      throwsArgumentError,
    );
    expect(table.data.single['id'], 1);
    expect(table.columns.single.prop, 'before');
    expect(table.visibleColumns.single.prop, 'before');
    expect(changes, 0);
    for (var i = 0; i < 2; i++) {
      table.update(
        data: next,
        columns: cols,
        columnWidths: const {'after': 96},
        rowHeights: const {2: 50},
        localSort: false,
        sortRequired: true,
      );
    }
    expect(table.data.single['id'], 2);
    expect(table.visibleColumns.single.prop, 'after');
    expect(table.columnWidths['after'], 96);
    expect(table.rowHeights[2], 50);
    expect(table.localSort, isFalse);
    expect(table.sortRequired, isTrue);
    expect(changes, 1);
  });

  test('同批切换本地排序和数据时，当前行按最终展示顺序补位', () {
    final table =
        TableController(
            data: const [
              {'id': 0},
            ],
            columns: const [.new(prop: 'id', initialSortAscending: true)],
          )
          ..sort('id')
          ..currentRowKey = 0;
    addTearDown(table.dispose);
    table.update(
      data: const [
        {'id': 4},
        {'id': 3},
      ],
      localSort: false,
    );
    expect(table.currentRowKey, 4);
  });

  test('行键和数据一起更换时先按旧键记住当前位置，按新键定位新行', () {
    final table = TableController(
      rowKey: 'old',
      data: const [
        {'old': 1},
        {'old': 2},
      ],
    )..currentRowKey = 2;
    addTearDown(table.dispose);
    var changes = 0;
    table.addListener(() => changes++);
    table.update(
      rowKey: 'new',
      data: const [
        {'new': 3},
        {'new': 4},
      ],
    );
    expect(changes, 1);
    expect(table.currentRowKey, 4);
    expect(table.currentRow, same(table.data.last));
    expect(() => table.update(rowKey: 'missing'), throwsArgumentError);
    expect(table.rowKey, 'new');
    expect(changes, 1);
  });

  testWidgets('共享表头整份替换默认外观，显式 TableStyle 不再读取共享表头', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      columns: const [.new(title: '名称', prop: 'id')],
      data: const [
        {'id': 1},
      ],
    );
    addTearDown(controller.dispose);
    const header = Style(color: .new(0xff336699));
    final shared = find.byWidgetPredicate((w) => w is Div && identical(w.style, header));
    Widget scene(TableStyle? style) => _host(
      Div(
        style: const .new(vars: {Tokens.table: TableThemeData(headerStyle: header)}),
        child: Table(controller: controller, style: style),
      ),
    );
    await tester.pumpWidget(scene(null));
    expect(shared, findsOneWidget);
    expect(tester.renderObject<RenderDiv>(shared).committedResolvedStyle.box.bgColor, isNull);
    await tester.pumpWidget(scene(const .new()));
    expect(shared, findsNothing);
    expect(_text('名称'), findsOneWidget);
  });

  testWidgets('旧表头命令不能清除其他列排序或改写新控制器', (tester) async {
    final headers = <Object, TableHeaderCellScope>{};
    TableController controller() => .new(
      columns: const [
        .new(prop: 'a', initialSortAscending: true),
        .new(prop: 'b', initialSortAscending: true),
      ],
      headerCellBuilder: (_, cell) {
        headers[cell.header.columnKey] = cell;
        return cell.defaultCell;
      },
    );
    final first = controller()..sort('a');
    final second = controller();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(_host(Table(controller: first)));
    final old = headers['a']!;
    first.sort('b');
    old.clearSort!();
    expect(first.sortState?.columnKey, 'b');
    await tester.pumpWidget(_host(Table(controller: second)));
    old.sort!(false);
    expect(second.sortState, isNull);
    old.toggleSort!();
    expect(second.sortState, isNull);
    final current = headers['a']!;
    current.toggleSort!();
    expect(second.sortState, (columnKey: 'a', ascending: true));
    second.update(
      columns: const [
        .new(prop: 'b', initialSortAscending: false),
        .new(prop: 'c'),
      ],
    );
    current.sort!(false);
    expect(second.sortState, (columnKey: 'a', ascending: true));

    await tester.pump();
    expect(headers['c']!.toggleSort, isNull);
    expect(headers['c']!.sort, isNull);
    final descending = headers['b']!;
    descending.toggleSort!();
    expect(second.sortState, (columnKey: 'b', ascending: false));
    descending.toggleSort!();
    expect(second.sortState, (columnKey: 'b', ascending: true));
    descending.toggleSort!();
    expect(second.sortState, isNull);
  });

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

  testWidgets('拖动表头优先匹配顶层键，换序后按新下标移动整个分组', (tester) async {
    final controller = TableController(
      columnReorderable: true,
      columns: const [
        .new(
          key: 'group',
          title: '分组',
          children: [
            .new(key: 'b', visible: false),
            .new(key: 'a', title: '甲', width: 80),
          ],
        ),
        .new(key: 'b', title: '乙', width: 80),
        .new(key: 'c', title: '丙', width: 80),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller)));

    Future<void> dragToEnd(String title) async {
      final gesture = await tester.startGesture(tester.getCenter(_text(title)), kind: .mouse);
      await gesture.moveBy(const .new(20, 0));
      await tester.pump();
      await gesture.moveBy(const .new(160, 0));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await dragToEnd('乙');
    expect(controller.columnOrderKeys, ['group', 'c', 'b']);
    await dragToEnd('甲');
    expect(controller.columnOrderKeys, ['c', 'b', 'group']);

    // 叶子和另一个顶层分组同名时，拖动仍应依据实际所属分组，而非重新按字符串查找。
    controller.update(
      columns: const [
        .new(
          key: 'first',
          title: '甲组',
          children: [.new(prop: 'same', title: '甲', width: 80)],
        ),
        .new(
          key: 'same',
          title: '乙组',
          children: [.new(prop: 'b', title: '乙', width: 80)],
        ),
        .new(key: 'last', title: '丙', width: 80),
      ],
    );
    await tester.pumpAndSettle();
    await dragToEnd('甲');
    expect(controller.columnOrderKeys, ['same', 'last', 'first']);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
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
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) {
            if (n.depth == 0) ranges[n.metrics.axis] = n.metrics.maxScrollExtent;
            return false;
          },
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
    controller.update(
      data: const [
        {'id': 1},
      ],
    );
    controller.setColumnWidth('name', 100);
    await tester.pump();
    expect(scroll.offset2D, Offset.zero);
    await tester.pumpAndSettle();
    expect(scroll.offset2D, Offset.zero);
    expect(ranges, {Axis.horizontal: 0.0, Axis.vertical: 0.0});
  });

  testWidgets('双轴收缩首帧、同窗微移的冻结带和正文绘制、命中、语义一致', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 30; i++) {'id': i},
      ],
      columns: [
        for (final key in ['L', 'A', 'B', 'C', 'D', 'E', 'R'])
          .new(
            key: key,
            title: key,
            align: .center,
            fixed: switch (key) {
              'L' => .left,
              'R' => .right,
              _ => null,
            },
            width: key == 'L' || key == 'R' ? 60 : 100,
            slotBuilder: (_, cell) {
              final label = '$key${cell.rowKey}';
              return RepaintBoundary(
                child: Div(
                  key: ValueKey(label),
                  semantics: .new(container: true, label: label),
                  style: const .new(width: 16, height: 16, bgColor: .new(0xff112233)),
                ),
              );
            },
          ),
      ],
      pinnedRowKeys: const [0],
      summaryBuilder: (_, cell) => '合计${cell.columnKey}',
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          style: const .new(height: 240, gridLines: false, cellPadding: .zero),
        ),
      ),
    );
    final state = tester.state<ScrollState>(find.byType(Scroll));
    final origin = tester.getTopLeft(find.byType(Table));
    await state.scrollTo(x: 300, y: state.maxScrollExtent);
    await tester.pump();
    expect(find.byKey(const ValueKey('E29')).hitTestable(), findsOneWidget);

    // 单看 getTopLeft 可能只验证了 applyPaintTransform，额外核对实际合成树上的平移。
    void check(String label, double x, double y) {
      final marker = find.byKey(ValueKey(label));
      final rect = Rect.fromCenter(center: origin + Offset(x, y), width: 16, height: 16);
      expect(tester.getRect(marker), rect);
      expect(marker.hitTestable(), findsOneWidget);
      var painted = Offset.zero;
      for (Layer? layer = tester.layerListOf(marker).first; layer != null; layer = layer.parent) {
        if (layer is OffsetLayer) painted += layer.offset;
      }
      expect(painted, rect.topLeft);
      final node = tester.getSemantics(marker);
      expect(node.label, label);
      expectSemanticsRect(globalSemanticsRect(node), physicalSemanticsRect(tester, rect));
    }

    controller.update(
      data: controller.data.take(9),
      columns: controller.columns.where((column) => column.key != 'D' && column.key != 'E'),
    );
    await tester.pump();
    expect(state.offset2D, const Offset(100, 200));
    expect(tester.getCenter(_text('B')), origin + const .new(110, 20));
    expect(tester.getCenter(_text('合计B')), origin + const .new(110, 220));
    check('B0', 110, 60);
    check('L6', 30, 100);
    check('B7', 110, 140);
    check('C8', 210, 180);
    check('R8', 290, 180);
    expect(find.byKey(const ValueKey('E29')), findsNothing);

    // 先露出上一行一部分，再移动 3px；第二步没有任何行进出挂载窗口。
    state.jumpTo(197);
    await tester.pump();
    check('B7', 110, 143);
    state.jumpTo(194);
    await tester.pump();
    check('B7', 110, 146);
    check('B0', 110, 60);
  });

  testWidgets('显露固定列只动纵轴，中列按左右冻结带之间的实际窗口显露', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 20; i++) {'id': i, 'l': 'L$i', 'a': 'A$i', 'b': 'B$i', 'c': 'C$i', 'r': 'R$i'},
      ],
      columns: const [
        .new(prop: 'l', fixed: .left, width: 60),
        .new(prop: 'a', width: 100),
        .new(prop: 'b', width: 100),
        .new(prop: 'c', width: 100),
        .new(prop: 'r', fixed: .right, width: 60),
      ],
    );
    addTearDown(controller.dispose);
    final taps = <Object?>[];
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          event: .new(onCellTap: (cell) => taps.add(cell.value)),
        ),
      ),
    );
    Future<void> tapCenter(String target, String expected) async {
      await tester.tapAt(tester.getCenter(_text(target)));
      await tester.pump();
      expect(taps, [expected]);
      taps.clear();
    }

    final state = tester.state<ScrollState>(find.byType(Scroll));
    await state.scrollTo(x: 70);
    await tester.pump();
    await state.ensureVisible(tester.element(_text('R2')), alignment: 0);
    await tester.pump();
    expect(state.offset2D, const Offset(70, 80));
    await Scroll.reveal(tester.element(_text('L2')), alignment: 1);
    await tester.pump();
    expect(state.offset2D, const Offset(70, 0));
    await tapCenter('A2', 'L2');
    await state.ensureVisible(tester.element(_text('A2')));
    await tester.pump();
    expect(state.offset2D, Offset.zero);
    await tapCenter('A2', 'A2');
    await state.scrollTo(x: 30);
    await tester.pump();
    await tapCenter('C2', 'R2');
    await state.ensureVisible(tester.element(_text('C2')));
    await tester.pump();
    expect(state.offset2D, const Offset(100, 0));
    await tapCenter('C2', 'C2');
    // 焦点的 showOnScreen 要把原单元格传给副轴，不能只传主轴显露后的矩形。
    await state.scrollTo(x: 70, y: 10);
    await tester.pump();
    tester.renderObject(_text('A0')).showOnScreen();
    await tester.pump();
    expect(state.offset2D, Offset.zero);
    await tapCenter('A0', 'A0');

    // 固定第 0 行在正文之外，但中列仍使用正文的 X；显露它不能扰动正文的 Y。
    controller.pinnedRowKeys = const [0];
    await tester.pump();
    await state.scrollTo(x: 70, y: 80);
    await tester.pump();
    await tapCenter('A0', 'L0');
    await state.ensureVisible(tester.element(_text('A0')));
    await tester.pump();
    expect(state.offset2D, const Offset(0, 80));
    await tapCenter('A0', 'A0');
    await state.scrollTo(x: 30);
    await tester.pump();
    await tapCenter('C0', 'R0');
    tester.renderObject(_text('C0')).showOnScreen();
    await tester.pump();
    expect(state.offset2D, const Offset(100, 80));
    await tapCenter('C0', 'C0');
    await state.scrollTo(x: 70);
    await tester.pump();
    await Scroll.reveal(tester.element(_text('A0')));
    await tester.pump();
    expect(state.offset2D, const Offset(0, 80));
    await tapCenter('A0', 'A0');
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
    controller.update(
      data: [
        for (var i = 0; i < 30; i++) {'id': i},
      ],
    );
    await tester.pumpAndSettle();
    expect(_text('暂无记录'), findsNothing);
    state.jumpTo(400);
    await tester.pumpAndSettle();
    expect(state.offset2D, const Offset(100, 400));
    controller.update(data: const []);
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

  testWidgets('高于正文窗口的空态可滚至操作区，填入数据后清除空态行程', (tester) async {
    var taps = 0;
    final controller = TableController(
      rowKey: 'id',
      columns: const [.new(prop: 'id', width: 260)],
      emptyBuilder: (_, _) => Div(
        key: const ValueKey('空态操作'),
        style: const .new(width: 30, height: 20, bgColor: .new(0xff112233)),
        event: .new(onTap: (_) => taps++),
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Center(
          child: Table(controller: controller, style: const .new(height: 160, headerHeight: 40, emptyHeight: 400)),
        ),
      ),
    );
    final state = tester.state<ScrollState>(find.byType(Scroll));
    final control = find.byKey(const ValueKey('空态操作'));
    final origin = tester.getTopLeft(find.byType(Table));
    expect(state.viewportDimension, 120);
    expect(state.maxScrollExtent, 280);
    expect(control.hitTestable(), findsNothing);
    await state.scrollTo(y: 140);
    await tester.pump();
    expect(tester.getCenter(control), origin + const .new(160, 100));
    await tester.tapAt(tester.getCenter(control));
    await tester.pump();
    expect(taps, 1);
    controller.update(
      data: const [
        {'id': '正文'},
      ],
    );
    await tester.pump();
    expect(state.offset, 0);
    expect(state.maxScrollExtent, 0);
    expect(_text('正文'), findsOneWidget);
  });

  testWidgets('自动行高切换定高或内容缩短，首帧丢弃高行实测并铺满新窗口', (tester) async {
    var contentHeight = 300.0;
    final controller = TableController(
      rowKey: 'id',
      showHeader: false,
      data: [
        for (var i = 0; i < 12; i++) {'id': i},
      ],
      columns: [
        .new(
          prop: 'id',
          slotBuilder: (_, cell) => SizedBox(key: ValueKey('内容${cell.rowKey}'), width: 16, height: contentHeight),
        ),
      ],
    );
    addTearDown(controller.dispose);
    Widget mount(bool auto) => _host(
      Table(
        controller: controller,
        style: .new(height: 240, rowHeight: 20, autoRowHeight: auto, cellPadding: .zero, gridLines: false),
      ),
    );
    await tester.pumpWidget(mount(true));
    final state = tester.state<ScrollState>(find.byType(Scroll));
    expect(state.maxScrollExtent, 12 * 300 - 240);
    void checkShortRows() {
      expect(tester.takeException(), isNull);
      expect(tester.state<ScrollState>(find.byType(Scroll)), same(state));
      expect(state.maxScrollExtent, 0);
      expect(state.offset, 0);
      final first = tester.getTopLeft(find.byKey(const ValueKey('内容0')));
      expect(tester.getTopLeft(find.byKey(const ValueKey('内容11'))), first + const .new(0, 220));
    }

    await tester.pumpWidget(mount(false));
    checkShortRows();
    await tester.pumpWidget(mount(true));
    state.jumpTo(1500);
    await tester.pump();
    expect(state.offset, 1500);
    await tester.pumpWidget(mount(false));
    checkShortRows();
    // 不换模式，只缩短内容。旧估值使每轮最多多看到一行，超过八轮也属于有效测量。
    await tester.pumpWidget(mount(true));
    expect(state.maxScrollExtent, 12 * 300 - 240);
    contentHeight = 20;
    await tester.pumpWidget(mount(true));
    checkShortRows();
  });

  testWidgets('无界高度按正文自然收缩，自动行高包含横向离窗列的实测高度', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': '甲'},
        {'id': '乙'},
      ],
      columns: [
        const .new(prop: 'id', width: 400),
        .new(
          key: 'tall',
          width: 100,
          slotBuilder: (_, cell) => Div(
            key: ValueKey('高列${cell.rowKey}'),
            style: const .new(width: 16, height: 64, bgColor: .new(0xff112233)),
          ),
        ),
      ],
    );
    addTearDown(controller.dispose);
    // 非 flex 子项拿到无界纵向约束。第二列初始完全在右侧窗口外。
    await tester.pumpWidget(
      _host(
        Column(
          crossAxisAlignment: .stretch,
          children: [Table(controller: controller, style: const .new(autoRowHeight: true, gridLines: false))],
        ),
      ),
    );
    final state = tester.state<ScrollState>(find.byType(Scroll));
    expect(state.viewportDimension, 128);
    expect(state.maxScrollExtent, 0);
    expect(state.dimensionsOf(.horizontal)!.max, 180);
    expect(tester.getTopLeft(_text('乙')) - tester.getTopLeft(_text('甲')), const Offset(0, 64));
    await state.scrollTo(x: 180);
    await tester.pump();
    expect(find.byKey(const ValueKey('高列乙')).hitTestable(), findsOneWidget);
    expect(state.viewportDimension, 128);
  });

  testWidgets('按行键向前远跳，首次实测变高的目标行仍在首帧贴住窗口顶部', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      showHeader: false,
      data: [
        for (var i = 0; i < 1000; i++) {'id': i},
      ],
      columns: [
        .new(
          prop: 'id',
          slotBuilder: (_, cell) => Div(
            key: ValueKey('行${cell.rowKey}'),
            style: .new(
              width: 320,
              height: const {100, 101, 102}.contains(cell.rowKey) ? 120 : 40,
              bgColor: const .new(0xff112233),
            ),
          ),
        ),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Center(
          child: Table(
            controller: controller,
            style: const .new(height: 120, rowHeight: 40, autoRowHeight: true, gridLines: false, cellPadding: .zero),
          ),
        ),
      ),
    );
    final state = tester.state<ScrollState>(find.byType(Scroll));
    final window = tester.getRect(find.byType(Table));
    expect(state.viewportDimension, 120);
    expect(await controller.scrollTo(900), isTrue);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey('行900'))), window.topLeft);

    // 估算窗口为 100..102，实测后仅第 100 行就占满窗口；三行都不在新锚点之前。
    expect(await controller.scrollTo(100), isTrue);
    await tester.pump();
    expect(state.offset, 4000);
    final target = find.byKey(const ValueKey('行100'));
    expect(tester.getRect(target), window);
    expect(target.hitTestable(), findsOneWidget);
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
  const customCheck = SizedBox.square(key: ValueKey('check'), dimension: 10);
  const customMixed = SizedBox.square(key: ValueKey('mixed'), dimension: 10);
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
    expect(controller.selectedRowCount, 1, reason: '计入本页已选的锁定行，不计入跨页键');
    controller.select({'id': 2, 'locked': true});
    expect(read(), TableSelectionState.all);
    expect(controller.selectedRowCount, 2);
    expect(visits, 4);
    controller.toggleAllSelection(where: selectable);
    expect(controller.selectedRowKeys, {1, 3});
    expect(controller.selectedRowCount, 1);
    expect(read(), TableSelectionState.none);
    controller.update(
      data: const [
        {'id': 3},
        {'id': 2},
      ],
    );
    expect(read(), TableSelectionState.partial);
    controller.update(columns: const [TableColumn(prop: 'id')]);
    final previous = visits;
    controller.select(controller.data.last);
    expect(visits, previous, reason: '替换列后旧选择条件不再常驻');
  });

  test('新查询不留住旧闭包；有条件批量取消只动本页，无条件也清空跨页键', () {
    final controller = TableController(
      data: const [
        {'id': 1},
        {'id': 2},
      ],
    )..selectedRowKeys = [3];
    addTearDown(controller.dispose);
    var visits = 0;
    controller.selectionState(where: (_) => ++visits > 0);
    bool first(TableRow row) => row['id'] == 1;
    controller.selectionState(where: first);
    controller.select(controller.data.first);
    expect(visits, 2);
    controller.selectAll();
    expect(controller.selectedRowKeys, {1, 2, 3});
    controller.unselectAll(where: first);
    expect(controller.selectedRowKeys, {2, 3});
    controller.unselectAll();
    expect(controller.selectedRowKeys, isEmpty);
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
    expect(controller.selectedRowCount, 1);
    expect(controller.selectionState(), TableSelectionState.partial);
    controller.selectedRowKeys = const <TableRow>[
      {'id': 2, 'locked': true},
      {'id': 5},
    ].map(controller.rowKeyOf);
    expect(controller.selectedRows, [controller.data[2], controller.data[5]]);
    controller.selectedRowKeys = [5, 2];
    controller.selectedRowKeys = [2];
    controller.toggleSelection(controller.data[5]);
    controller.unselectAll();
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
    expect(controller.selectedRowCount, 10000);
    expect(controller.selectionState(), TableSelectionState.all);
    expect(read(), TableSelectionState.all);
    controller.selectedRowKeys = [12000];
    expect(controller.selectedRowCount, 0);
    expect(controller.selectionState(), TableSelectionState.none);
    expect(read(), TableSelectionState.none);
  });

  testWidgets('内置控件列不受普通内边距挤压，勾选的禁用、混合和全选状态可读', (tester) async {
    final saved = Components.instance;
    addTearDown(() => Components.instance = saved);
    Components.instance = const _CustomChecks(customCheck, customMixed);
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
          style: const TableStyle(
            controlHitSize: 40,
            cellPadding: EdgeInsets.symmetric(horizontal: 18),
            expand: Style(width: 40, height: 40, alignment: .center),
          ),
        ),
      ),
    );
    final checks = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.checked != null);
    final arrows = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    bool? expanded(Finder arrow) =>
        tester.getSemantics(arrow).getSemanticsData().flagsCollection.isExpanded.toBoolOrNull();
    expect(checks, findsNWidgets(4));
    expect(arrows, findsNWidgets(3));
    expect(expanded(arrows.first), isFalse);
    expect(tester.widget<Div>(arrows.first).style?.onDisabled, isNull);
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
    expect(find.byWidget(customMixed), findsOneWidget);
    expect(find.byWidget(customCheck), findsOneWidget);
    tester.widget<Div>(mixed).semantics!.properties.onTap!();
    await tester.pump();
    expect(controller.selectedRowKeys, {1, 2});
    expect(mixed, findsNothing);
    expect(find.byWidget(customCheck), findsNWidgets(3));
    expect(find.byWidget(customMixed), findsNothing);
    await tester.tapAt(tester.getCenter(arrows.first));
    await tester.pumpAndSettle();
    expect(_text('详情'), findsOneWidget);
    expect(expanded(arrows.first), isTrue);
    expect(expanded(arrows.last), isFalse);
    expect(tester.widget<Div>(arrows.first).selected, isFalse);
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
        TableColumn(title: 'Name', prop: 'name', initialSortAscending: true),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller)));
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
        TableColumn(title: 'Name', prop: 'name', initialSortAscending: true),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(Table(controller: controller)));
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

  testWidgets('表格选择框只在 Enter 首按和空格松开时切换，不重复提交或触发行点击', (tester) async {
    final changes = <bool?>[];
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1},
      ],
      columns: const [.new(type: .checkbox)],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Table(
          controller: controller,
          event: .new(
            onSelectionChanged: (change) => changes.add(change.selected),
            onCellTap: (_) => fail('选择框不能触发单元格点击'),
            onRowTap: (_) => fail('选择框不能触发行点击'),
          ),
        ),
      ),
    );
    await tester.tapAt(_checkboxCenters(tester).last, kind: .mouse);
    await tester.pump();
    expect(controller.selectedRowKeys, {1});
    await tester.sendKeyDownEvent(.enter);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.pump(const .new(milliseconds: 200));
    await tester.sendKeyRepeatEvent(.enter);
    await tester.sendKeyUpEvent(.enter);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.sendKeyDownEvent(.space);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.sendKeyUpEvent(.space);
    expect(controller.selectedRowKeys, {1});
    await tester.sendKeyEvent(.numpadEnter);
    expect(controller.selectedRowKeys, isEmpty);
    await tester.pump();
    expect(changes, [true, false, true, false]);
    expect(controller.currentRowKey, isNull);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  }, timeout: Timeout(Duration(seconds: 1)));

  testWidgets('无国际化和外部图标时，全选和半选标记保持白色居中，不随正文字号缩放', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: const [
        {'id': 1},
        {'id': 2},
      ],
      columns: const [TableColumn(type: TableColumnType.checkbox)],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        MediaQuery(
          data: const .new(textScaler: .linear(2)),
          child: Table(controller: controller),
        ),
      ),
    );
    final checkboxes = _checkboxCenters(tester);
    expect(checkboxes, hasLength(3));
    expect(find.byType(Icon), findsNothing);
    await tester.tapAt(checkboxes[0]);
    await tester.pump();
    expect(controller.selectedRowKeys, {1, 2});
    expect(find.byWidget(icons.check as Icon), findsNWidgets(3));
    await tester.tapAt(checkboxes[1]);
    await tester.pump();
    expect(controller.selectedRowKeys, {2});
    for (final (mark, center) in [(icons.check, checkboxes.last), (icons.remove, checkboxes.first)]) {
      final icon = find.byWidget(mark as Icon);
      expect(icon, findsOneWidget);
      expect(tester.getCenter(icon), center);
      expect(tester.getSize(icon), const Size.square(12));
      expect(tester.element<DivElement>(icon).currentStyle.inheritedBox.iconColor, const Color(0xffffffff));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const TestBox(width: 0, height: 0));
  }, timeout: Timeout(Duration(seconds: 1)));
}

class const _CustomChecks(final Widget check, final Widget mixed) extends Components {
  @override
  TableState createTableState() => _TestTable(check, mixed);
}

class _TestTable(final Widget check, final Widget mixed) extends TableState {
  @override
  ({Object check, Object remove, Object expand, Object ascending, Object descending}) get icons {
    final defaults = super.icons;
    return (
      check: check,
      remove: mixed,
      expand: defaults.expand,
      ascending: defaults.ascending,
      descending: defaults.descending,
    );
  }
}
