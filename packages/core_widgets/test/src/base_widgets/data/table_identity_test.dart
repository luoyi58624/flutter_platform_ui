import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  testWidgets('翻页按正文实际窗口保留一行，方向键在首帧完整显露新测出的高行', (tester) async {
    final focus = FocusNode();
    final c = TableController(
      focusNode: focus,
      rowKey: 'id',
      data: [
        for (var i = 0; i < 100; i++) {'id': i},
      ],
      columns: [
        .new(
          prop: 'id',
          slotBuilder: (_, cell) => SizedBox(key: ValueKey(cell.rowKey), height: cell.rowKey == 3 ? 120 : 40),
        ),
      ],
    )..currentRowKey = 0;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Table(
            controller: c,
            style: const .new(height: 160, rowHeight: 40, autoRowHeight: true, gridLines: false, cellPadding: .zero),
          ),
        ),
      ),
    );
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    expect(scroll.viewportDimension, 120);
    focus.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(c.currentRowKey, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect((c.currentRowKey, scroll.offset), (3, 120));
    expect(tester.getBottomLeft(find.byKey(const ValueKey<Object>(3))).dy, tester.getBottomLeft(find.byType(Table)).dy);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    scroll.jumpTo(900);
    await tester.pump();
    expect(scroll.offset, 900);
  });

  testWidgets('原位换表时旧行测量、延迟命令和高亮修复均不能跨控制器', (tester) async {
    TableController data(double first) => TableController(
      rowKey: 'id',
      showHeader: false,
      data: [
        for (var i = 0; i < 100; i++) {'id': i},
      ],
      columns: [
        .new(
          prop: 'id',
          slotBuilder: (_, cell) => SizedBox(height: cell.rowKey == 0 ? first : 40),
        ),
      ],
    );
    final a = data(120), b = data(40);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      a.dispose();
      b.dispose();
    });
    Widget page(TableController c) => ElTestApp(
      home: Center(
        child: Table(
          controller: c,
          style: const .new(height: 120, rowHeight: 40, autoRowHeight: true, gridLines: false, cellPadding: .zero),
        ),
      ),
    );
    await tester.pumpWidget(page(a));
    final scroll = tester.state<ScrollState>(find.byType(Scroll));
    await a.scrollTo(50);
    await tester.pump();
    expect(scroll.maxScrollExtent, 3960);
    await tester.pumpWidget(page(b));
    expect(tester.state<ScrollState>(find.byType(Scroll)), same(scroll));
    expect(scroll.maxScrollExtent, 3880);

    scroll.jumpTo(0);
    b.update(data: b.data.take(99));
    final pending = b.scrollTo(90);
    await tester.pumpWidget(page(a));
    expect(await pending, isFalse);
    expect(scroll.offset, 0);

    a.currentRowKey = 99;
    a.update(data: a.data.take(99));
    b.currentRowKey = 98;
    await tester.pumpWidget(page(b));
    await tester.pump();
    expect(scroll.offset, 0);
    b.update(data: b.data.take(98));
    final latest = b.scrollTo(60);
    await tester.pump();
    expect(await latest, isTrue);
    expect(scroll.offset, 2400);
  });

  testWidgets('地址编辑器在表格刷新同帧离树时，不从已停用的焦点查询祖先', (tester) async {
    final address = FocusNode();
    final controller = TableController(
      rowKey: 'id',
      data: [
        {'id': 1},
      ],
      columns: [TableColumn(prop: 'id', title: '编号')],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      controller.dispose();
      address.dispose();
    });
    Widget screen(bool editing) => ElTestApp(
      home: Center(
        child: SizedBox(
          width: 348,
          child: Column(
            children: [
              if (editing) Input(focusNode: address, value: '文档') else const SizedBox(height: 30),
              Table(controller: controller, style: TableStyle(height: 206)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen(true));
    address.requestFocus();
    await tester.pumpAndSettle();
    expect(address.hasPrimaryFocus, isTrue);
    controller.update(
      data: [
        {'id': 2},
        {'id': 3},
      ],
    );
    await tester.pumpWidget(screen(false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(address.hasFocus, isFalse);
    expect(find.byType(Table), findsOne);
  });

  testWidgets('编辑器的导航键不触发行导航；跨千行重排只跟随尚在编辑的业务行，过滤删除则释放', (tester) async {
    final editorFocus = FocusNode();
    final tableFocus = FocusNode();
    final rows = [
      for (var i = 0; i < 2000; i++) {'id': i, 'name': '成员 $i'},
    ];
    var builds = 0;
    final controller = TableController(
      rowKey: 'id',
      focusNode: tableFocus,
      data: rows,
      columns: [
        TableColumn(prop: 'id', title: '编号', width: 80, initialSortAscending: true),
        TableColumn(
          prop: 'name',
          title: '姓名',
          slotBuilder: (_, cell) {
            builds++;
            return cell.rowKey == 1
                ? Input(value: '草稿', focusNode: editorFocus, style: const Style(height: 28))
                : cell.value;
          },
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      controller.dispose();
      tableFocus.dispose();
      editorFocus.dispose();
    });
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: Table(controller: controller, style: const TableStyle(height: 176, rowHeight: 44, headerHeight: 44)),
          ),
        ),
      ),
    );
    editorFocus.requestFocus();
    await tester.pumpAndSettle();
    final input = find.byType(Input);
    final editor = tester.state<InputState>(input);
    editor.debugBuffer.applyInput(0, 0, '中', composing: const TextRange(start: 0, end: 1));
    await tester.pump();

    Future<void> verify() async {
      await tester.pumpAndSettle();
      expect(tester.state<InputState>(input), same(editor));
      expect(editor.isComposing, isTrue);
      expect(editorFocus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(tester.getRect(find.byType(Table)).contains(tester.getCenter(input)), isTrue);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await verify();
    expect(controller.currentRowKey, isNull);
    controller.sort('id', ascending: false);
    await verify();
    expect(builds, lessThan(20), reason: '不能从原位置沿路挂载到末页');
    controller.pinnedRowKeys = [1];
    await verify();
    controller.pinnedRowKeys = [];
    await verify();
    // 删除的是另一条高亮记录。修复当前行后排队的滚动也不能覆盖正在输入的那一行。
    controller.currentRowKey = 1999;
    controller.update(data: rows.take(1999));
    await verify();
    expect(controller.currentRowKey, 1998);
    controller.update(data: rows.skip(2).take(20));
    await tester.pumpAndSettle();
    expect(input, findsNothing);
    expect(editorFocus.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    tableFocus.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(controller.currentRowKey, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('可见行排序/固定/展开和列重排不打断行内编辑器身份、组字与焦点', (tester) async {
    final focus = FocusNode();
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 1; i <= 3; i++) {'id': i, 'name': 'row $i'},
      ],
      columns: [
        TableColumn(type: .expanded, slotBuilder: (_, _) => SizedBox(height: 20)),
        TableColumn(prop: 'id', title: 'ID', width: 60, initialSortAscending: true),
        TableColumn(
          prop: 'name',
          title: 'Name',
          width: 140,
          slotBuilder: (_, cell) =>
              cell.rowKey == 1 ? Input(value: 'draft', focusNode: focus, style: Style(height: 28)) : cell.value,
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      controller.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: Table(controller: controller, style: TableStyle(height: 220)),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    final editor = tester.state<InputState>(find.byType(Input));
    editor.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    await tester.pump();
    Future<void> verify() async {
      await tester.pumpAndSettle();
      expect(tester.state<InputState>(find.byType(Input)), same(editor));
      expect(editor.isComposing, true);
      expect(focus.hasPrimaryFocus, true);
      expect(tester.testTextInput.hasAnyClients, true);
    }

    controller.sort('id', ascending: false);
    await verify();
    controller.moveColumnTo('name', 1);
    await verify();
    controller.expand(controller.data.first);
    await verify();
    controller.collapse(controller.data.first);
    await verify();
    controller.pinnedRowKeys = [1];
    await verify();
    controller.update(
      data: [
        for (final row in controller.data) {...row},
      ],
    );
    await verify();
    expect(tester.takeException(), isNull);
  });
}
