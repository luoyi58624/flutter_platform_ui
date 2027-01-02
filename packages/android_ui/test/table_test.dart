import 'dart:ui' show CheckedState;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TableState;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';
import 'support/ripple_frame.dart';

void main() {
  Finder text(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
  Finder mark(IconData icon) => find.byWidgetPredicate((w) => w is Div && w.child == icon);
  Finder control(String label) =>
      find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == label);
  final edit = find.byWidgetPredicate((w) => w is IconButton && w.icon == Icons.edit);
  TableController controller() => TableController(
    rowKey: 'id',
    data: [
      {'id': 1, 'name': 'Bob'},
      {'id': 2, 'name': 'Alice'},
    ],
    columns: [TableColumn(prop: 'name', title: 'Name', initialSortAscending: true)],
  );

  testWidgets('表格控件短按后仍有波纹，勾选、展开和排序重建不截断反馈', (tester) async {
    final data = TableController(
      data: [
        {'id': 1},
      ],
      columns: [
        TableColumn(type: .checkbox),
        TableColumn(type: .expanded, slotBuilder: (_, _) => '详情'),
        TableColumn(prop: 'id', title: 'ID', initialSortAscending: true),
        TableColumn(
          key: 'edit',
          width: 88,
          align: .center,
          slotBuilder: (_, _) => IconButton(icon: Icons.edit, onTap: (_) {}),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    await tester.pumpWidget(RippleFrame.host(SizedBox(height: 120, child: Table(controller: data))));

    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);

    // 圆形波纹按控件的扩散半径取样，不把点击热区当成绘制边界。排序表头整格着色。
    Future<void> check(Finder target, String name, {double? radius}) async {
      final rect = tester.getRect(target);
      await mouse.moveTo(rect.center);
      await tester.pumpAndSettle();
      final hover = await RippleFrame.capture(tester);
      await mouse.down(rect.center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final early = await RippleFrame.capture(tester);
      await mouse.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      final wave = await RippleFrame.capture(tester);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final settled = await RippleFrame.capture(tester);
      final sample = radius == null ? rect.topLeft + const Offset(8, 8) : rect.center + const Offset(12, 12);
      expect(wave.difference(settled, sample), greaterThan(12), reason: '$name 短按后应有可见波纹');
      if (radius == null) return;
      // 按下时只有内圈着色，松开后才扩到外圈。与同一交互状态比，排除悬停和选中行底色。
      if (radius > rect.shortestSide / 2) {
        expect(early.difference(hover, sample), greaterThan(12), reason: '$name 按住时内圈应已着色');
      }
      final probe = radius - 3;
      for (final x in [-probe, probe]) {
        final edge = rect.center + Offset(x, 0);
        expect(early.difference(hover, edge), isZero, reason: '$name 不应瞬间铺满');
        expect(wave.difference(settled, edge), greaterThan(12), reason: '$name 波纹应扩散到距中心 $probe 处');
        for (final y in [-probe, probe]) {
          expect(wave.difference(settled, rect.center + Offset(x, y)), isZero, reason: '$name 圆外不应染色');
        }
      }
    }

    await check(control('选择行 1'), '行选择', radius: 20);
    expect(data.selectedRowKeys, {1});
    await check(control('选择所有可选行'), '表头全选', radius: 20);
    expect(data.selectedRowKeys, isEmpty);
    await check(edit, '编辑', radius: 32);
    await check(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.header == true), '排序');
    final arrow = control('行详情 1');
    await check(arrow, '展开', radius: 32);
    expect(data.isExpanded(data.data.single), isTrue);
    await check(arrow, '收起', radius: 32);
    expect(data.isExpanded(data.data.single), isFalse);
  });

  testWidgets('禁用的全选、行选择和展开控件按住时没有波纹', (tester) async {
    final data = TableController(
      data: [
        {'id': 1},
      ],
      columns: [
        TableColumn(type: .checkbox, selectable: (_) => false),
        TableColumn(type: .expanded, expandable: (_) => false, slotBuilder: (_, _) => '详情'),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    await tester.pumpWidget(RippleFrame.host(Table(controller: data)));
    final before = await RippleFrame.capture(tester);
    for (final label in ['选择所有可选行', '选择行 1', '行详情 1']) {
      final center = tester.getCenter(control(label));
      final press = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final held = await RippleFrame.capture(tester);
      await press.up();
      await tester.pumpAndSettle();
      expect(held.difference(before, center + const Offset(12, 12)), isZero, reason: label);
    }
    expect(data.selectedRowKeys, isEmpty);
    expect(data.isExpanded(data.data.single), isFalse);
  });

  testWidgets('表头与行的全选、半选图标在 40 热区等比居中，悬停和展开不改变选中行', (tester) async {
    final data = TableController(
      data: const [
        {'id': 1},
        {'id': 2},
        {'id': 3},
      ],
      columns: [
        TableColumn(type: .checkbox, selectable: (row) => row['id'] != 3),
        TableColumn(
          type: .expanded,
          expandable: (row) => row['id'] != 3,
          slotBuilder: (_, cell) => '详情 ${cell.rowKey}',
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    await tester.pumpWidget(AndroidTestHost.build(SizedBox(width: 280, child: Table(controller: data))));
    final all = control('选择所有可选行');
    final first = control('选择行 1');
    final arrow = control('行详情 1');
    expect(find.byType(Checkbox<bool>), findsNWidgets(4));
    for (final id in [1, 2, 3]) {
      expect(control('行详情 $id'), findsOneWidget);
    }
    expect(tester.getSize(all), const Size.square(40));
    expect(tester.getSize(first), const Size.square(40));
    expect(tester.getSize(arrow), const Size.square(40));
    expect(tester.getSemantics(arrow).getSemanticsData().flagsCollection.isExpanded.toBoolOrNull(), isFalse);
    expect(tester.renderObject<RenderDiv>(control('行详情 3')).semantics!.properties.onTap, isNull);
    final disabled = tester.getSemantics(control('选择行 3')).getSemanticsData();
    expect(disabled.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
    expect(disabled.hasAction(.tap), isFalse);
    expect(mark(Icons.chevron_right), findsNWidgets(3));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(first));
    await tester.pumpAndSettle();
    final marker = find.descendant(of: first, matching: mark(Icons.check_box_outline_blank));
    final hover = find.descendant(
      of: find.ancestor(of: marker, matching: find.byType(Stack)).first,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor?.a == .08),
    );
    expect(tester.getCenter(hover), tester.getCenter(marker));
    expect(tester.getSize(hover), const Size.square(40));
    await mouse.down(tester.getCenter(first));
    await mouse.up();
    await tester.pumpAndSettle();
    final checked = mark(Icons.check_box);
    final mixed = mark(Icons.indeterminate_check_box);
    expect(tester.getSize(checked), const Size.square(40));
    expect(tester.getSize(mixed), const Size.square(40));
    expect(tester.getCenter(checked), tester.getCenter(first));
    expect(tester.getCenter(mixed), tester.getCenter(all));
    final header = tester.getSemantics(all).getSemanticsData();
    expect(header.label, '选择所有可选行');
    expect(header.flagsCollection.isChecked, CheckedState.mixed);
    expect(tester.widget<Div>(checked).style!.iconSize, 24);
    await tester.tapAt(tester.getCenter(arrow));
    await tester.pumpAndSettle();
    expect(text('详情 1'), findsOneWidget);
    expect(tester.getSemantics(arrow).getSemanticsData().flagsCollection.isExpanded.toBoolOrNull(), isTrue);
    expect(tester.widget<Div>(arrow).selected, isFalse);
    expect(data.selectedRowKeys, {1});
    await tester.tapAt(tester.getCenter(all));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(all).getSemanticsData().flagsCollection.isChecked, CheckedState.isTrue);
    expect(data.selectedRowKeys, {1, 2});
    expect(checked, findsNWidgets(3));
    expect(mixed, findsNothing);
  });

  testWidgets('自定义标记仍复用受控复选框，同帧撤销勾选后键盘和读屏都以表格为准', (tester) async {
    final data = TableController(
      data: [
        {'id': 1},
      ],
      columns: [TableColumn(type: .checkbox)],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    var requests = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(
            vars: {
              Tokens.table: AndroidTableThemeData(
                styleBuilder: (skin) => skin.copyWith(selection: skin.selection.copyWith(width: 16, height: 16)),
              ),
            },
          ),
          child: Table(
            controller: data,
            event: TableEvent(
              onSelectionChanged: (_) {
                if (++requests == 1) data.unselectAll();
              },
            ),
          ),
        ),
      ),
    );
    final row = control('选择行 1');
    final all = control('选择所有可选行');
    expect(find.byType(Checkbox<bool>), findsNWidgets(2));
    await tester.tapAt(tester.getCenter(row), kind: .mouse);
    await tester.pumpAndSettle();
    expect(data.selectedRowKeys, isEmpty);
    final rowData = tester.getSemantics(row).getSemanticsData();
    expect(rowData.label, '选择行 1');
    expect(rowData.flagsCollection.isChecked, CheckedState.isFalse);
    expect(mark(Icons.check), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(data.selectedRowKeys, {1});
    expect(tester.getSize(mark(Icons.check).first), const Size.square(16));
    final header = tester.getSemantics(all);
    header.owner!.performAction(header.id, .tap);
    await tester.pumpAndSettle();
    expect(data.selectedRowKeys, isEmpty);
    expect(requests, 3);
  });

  testWidgets('尾部排序标题不被图标遮挡，键盘切换三态，RTL 镜像显示列而不改业务顺序', (tester) async {
    final data = TableController(
      data: const [
        {'id': 1, 'n': 3},
        {'id': 2, 'n': 9},
      ],
      columns: const [
        TableColumn(type: .checkbox),
        TableColumn(title: '待办', prop: 'n', align: .end, initialSortAscending: false),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    final order = data.columnOrderKeys;
    final header = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.header == true);
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(width: 168, child: Table(controller: data)),
          direction: direction,
        ),
      );
      final title = tester.getRect(text('待办'));
      final indicator = tester.getRect(mark(Icons.unfold_more));
      expect(indicator.overlaps(title), isFalse);
      expect(indicator.center.dx < title.center.dx, direction == .ltr);
      expect(tester.getCenter(control('选择所有可选行')).dx < title.center.dx, direction == .ltr);
      await tester.tapAt(indicator.center, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(mark(Icons.arrow_downward), findsOneWidget);
      expect(tester.widget<Div>(header).semantics!.properties.value, '降序');
      expect(data.sortedRows(data.data).first['id'], 2);
      // 表头与实际数值均按行尾对齐，切换排序不仅改变标记，也重排相应的展示行。
      final firstValue = find.byWidgetPredicate((w) => w is Div && w.child == 9);
      final secondValue = find.byWidgetPredicate((w) => w is Div && w.child == 3);
      expect(tester.getCenter(firstValue).dy, lessThan(tester.getCenter(secondValue).dy));
      final padding = tester.renderObject<RenderDiv>(firstValue).resolvedPadding;
      final number = padding.deflateRect(tester.getRect(firstValue));
      expect(tester.widget<Div>(firstValue).style?.textAlign, TextAlign.end);
      expect(direction == .ltr ? number.right : number.left, direction == .ltr ? title.right : title.left);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(mark(Icons.arrow_upward), findsOneWidget);
      expect(tester.widget<Div>(header).semantics!.properties.value, '升序');
      expect(tester.getCenter(firstValue).dy, greaterThan(tester.getCenter(secondValue).dy));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(data.sortState, isNull);
      expect(data.columnOrderKeys, order);
      expect(mark(Icons.unfold_more), findsOneWidget);
    }
  });

  testWidgets('行内展开、勾选、独立编辑按钮只派发自身动作，不触发行或单元格点击', (tester) async {
    final log = <String>[];
    final data = TableController(
      data: const [
        {'id': 7},
      ],
      columns: [
        const TableColumn(type: .checkbox),
        TableColumn(type: .expanded, slotBuilder: (_, _) => '关于成员'),
        TableColumn(
          key: 'edit',
          slotBuilder: (_, cell) => IconButton(
            icon: Icons.edit,
            tooltip: '编辑成员',
            onTap: (event) {
              event.stopPropagation();
              log.add('编辑 ${cell.rowKey}');
            },
          ),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 240,
          child: Table(
            controller: data,
            event: TableEvent(
              onSelectionChanged: (change) => log.add('选择 ${change.row?.rowKey}'),
              onExpansionChanged: (row, _) => log.add('展开 ${row['id']}'),
              onCellTap: (_) => log.add('单元格'),
              onRowTap: (_) => log.add('行'),
            ),
          ),
        ),
      ),
    );
    for (final action in [control('行详情 1'), control('选择行 1'), edit]) {
      await tester.tapAt(tester.getCenter(action));
      await tester.pumpAndSettle();
    }
    expect(log, ['展开 7', '选择 7', '编辑 7']);
    expect(data.currentRowKey, isNull);
    expect(data.selectedRowKeys, {7});
    expect(text('关于成员'), findsOneWidget);
  });

  testWidgets('应用切换平台和 M2 图标集时排序标记跟随更新', (tester) async {
    final data = controller()..sort('name');
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    for (final icons in [PlatformIcons.current, const AndroidPlatformIcons()]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(width: 240, child: Table(controller: data)),
          components: TestIconPreset(icons),
        ),
      );
      expect(find.byWidgetPredicate((w) => w is Div && w.child == icons.sortAscending), findsOneWidget);
      expect(mark(Icons.arrow_upward), icons is AndroidPlatformIcons ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('48/56 行头高度和控件尺寸，主题按层合并，双倍字号保留 28 像素行内留白', (tester) async {
    final data = controller();
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SizedBox(
              width: 320,
              child: Div(
                style: .new(
                  vars: {Tokens.table: TableThemeData(rowStyle: .new(bgColor: .new(0xff123456)))},
                ),
                child: Div(
                  style: .new(
                    vars: {Tokens.table: TableThemeData(rowStyle: .new(color: .new(0xffabcdef)))},
                  ),
                  child: Table(controller: data),
                ),
              ),
            ),
          ),
        ),
      );
      final skin = tester.state<TableState>(find.byType(Table)).style;
      expect((skin.rowHeight, skin.headerHeight), (20 * scale + 28, 20 * scale + 36));
      expect((skin.controlHitSize, skin.minColumnWidth), (40, 48));
      expect(skin.cellPadding, EdgeInsets.symmetric(horizontal: 16));
      expect((skin.header.fontSize, skin.header.fontWeight), (12, FontWeight.w500));
      expect((skin.selection.width, skin.selection.height), (18, 18));
      expect(skin.row.bgColor, Color(0xff123456));
      expect(skin.row.color, Color(0xffabcdef));
      expect(skin.horizontalGridLines, true);
      expect(skin.verticalGridLines, false);
    }
    await tester.pumpWidget(Div());
  });

  testWidgets('排序、行选择与当前行事件仍只派发一次，当前行使用 M2 主色浅底', (tester) async {
    final data = TableController(
      rowKey: 'id',
      data: [
        {'id': 1, 'name': 'Bob'},
        {'id': 2, 'name': 'Alice'},
      ],
      columns: [
        TableColumn(type: .checkbox),
        TableColumn(prop: 'name', title: 'Name', initialSortAscending: true),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    var sorts = 0, selections = 0, currents = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          child: Table(
            controller: data,
            event: TableEvent(
              onSort: (_) => sorts++,
              onSelectionChanged: (_) => selections++,
              onCurrentChanged: (_) => currents++,
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(text('Name')));
    await tester.pumpAndSettle();
    expect(sorts, 1);
    expect(data.sortedRows(data.data).first['name'], 'Alice');
    final checks = find.byWidgetPredicate(
      (w) => w is Div && w.semantics?.properties.checked != null && w.style?.width == 40 && w.style?.height == 40,
    );
    final centers = [for (final element in checks.evaluate()) tester.getCenter(find.byWidget(element.widget))]
      ..sort((a, b) => a.dy.compareTo(b.dy));
    await tester.tapAt(centers[1]);
    await tester.pumpAndSettle();
    expect(data.selectedRowKeys, {2});
    expect((selections, currents), (1, 0));
    await tester.tapAt(tester.getCenter(text('Alice')));
    await tester.pumpAndSettle();
    expect(data.currentRowKey, 2);
    expect(currents, 1);
    final skin = tester.state<TableState>(find.byType(Table)).style;
    final vars = Div.of(tester.element(text('Alice')));
    expect(skin.currentRow!.bgColor, vars.primary.withValues(alpha: .08));
    expect(skin.currentRow!.onTap!.bgColor, vars.primary.withValues(alpha: .20));
    await tester.pumpWidget(Div());
  });

  testWidgets('末页过滤后仍可见的编辑器不重挂，反向重排后继续输入只写原业务行', (tester) async {
    final rows = [
      for (var id = 0; id < 80; id++) {'id': id, 'name': '成员$id'},
    ];
    final writes = <Object, String>{};
    final data = TableController(
      rowKey: 'id',
      data: rows,
      columns: [
        const TableColumn(prop: 'id', title: '编号', initialSortAscending: true, width: 80),
        TableColumn(
          prop: 'name',
          title: '姓名',
          slotBuilder: (_, cell) =>
              Input(value: cell.value as String, onChanged: (value) => writes[cell.rowKey] = value),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
    });
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 360,
          child: SizedBox(height: 200, child: Table(controller: data)),
        ),
      ),
    );
    final toTail = data.scrollTo(79);
    await tester.pumpAndSettle();
    expect(await toTail, isTrue);
    Finder editor(int id) => find.byWidgetPredicate((w) => w is Input && w.value == '成员$id');
    final mounted = {for (var id = 77; id < 80; id++) id: tester.state<InputState>(editor(id))};
    final target = editor(79);
    final origin = tester.getCenter(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    mounted[79]!.debugBuffer.applyInput(0, 0, '陆', composing: const TextRange(start: 0, end: 1));
    await tester.pump();
    data.update(data: rows.skip(77).map((row) => {...row}));
    await tester.pumpAndSettle();
    expect(tester.getCenter(target), origin);
    data.sort('id', ascending: false);
    await tester.pumpAndSettle();
    expect(tester.getCenter(target).dy, lessThan(origin.dy));
    for (final entry in mounted.entries) {
      expect(tester.state<InputState>(editor(entry.key)), same(entry.value));
    }
    expect(mounted[79]!.isComposing, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('陆小七');
    await tester.pumpAndSettle();
    expect(writes, {79: '陆小七'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('单元格编辑与主题重建保留组字、焦点和状态；虚拟滚动可揭示末行', (tester) async {
    final input = GlobalKey<InputState>();
    final focus = FocusNode();
    final data = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 80; i++) {'id': i, 'name': 'Item $i'},
      ],
      columns: [
        TableColumn(
          prop: 'name',
          title: 'Name',
          slotBuilder: (_, cell) => cell.rowKey == 0 ? Input(key: input, focusNode: focus, value: 'draft') : cell.value,
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      data.dispose();
      focus.dispose();
    });
    Widget scene(bool dark) => AndroidTestHost.build(
      SizedBox(
        width: 320,
        child: SizedBox(
          height: 200,
          child: Div(
            style: .new(
              vars: {Tokens.table: AndroidTableThemeData(styleBuilder: (style) => style.copyWith(stripe: true))},
            ),
            child: Table(controller: data),
          ),
        ),
      ),
      brightness: dark ? .dark : .light,
    );
    await tester.pumpWidget(scene(false));
    focus.requestFocus();
    await tester.pump();
    final editor = input.currentState!;
    editor.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    await tester.pumpWidget(scene(true));
    expect(input.currentState, same(editor));
    expect(editor.isComposing, true);
    expect(focus.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    final future = data.scrollTo(79);
    await tester.pumpAndSettle();
    expect(await future, true);
    expect(input.currentState, isNull, reason: '主动滚动仍须回收离屏编辑器');
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(text('Item 79'), findsOneWidget);
    expect(tester.getRect(find.byType(Table)).contains(tester.getCenter(text('Item 79'))), true);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Div());
  });
}
