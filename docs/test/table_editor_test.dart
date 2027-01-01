import 'dart:io';

import 'package:core_widgets/base_widgets.dart'
    show App, Button, Components, Table, TableController, TableState;
import 'package:core_widgets/cores.dart' show Div, Editable, EditableState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/gallery.dart' show ExampleGallery;
import 'package:docs/preview.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart' show WinRichEditBox, WinRichEditBoxState;

void main() {
  Finder label(String text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text);

  /// Use the same content width as a 280 px documentation preview with 24 px insets.
  Future<void> show(
    WidgetTester tester,
    String id, {
    double width = 232,
  }) async {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    Components.instance = ExampleGallery.componentsFor(id);
    await tester.pumpWidget(
      App(
        child: Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: width,
              height: entry.preview.size!.height - 48,
              child: KeyedSubtree(key: ValueKey(id), child: entry.build()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: id);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final command = find.byWidgetPredicate(
      (w) => w is Button && w.child == text,
    );
    await tester.tapAt(
      tester.getCenter(
        command.evaluate().isEmpty ? label(text).first : command.first,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: text);
  }

  TableController table(WidgetTester tester) =>
      tester.widget<Table>(find.byType(Table)).controller;

  testWidgets('列分组、方向与隐藏状态由实际控制器驱动', (tester) async {
    await show(tester, 'baseTableHeaders', width: 510);
    expect(label('This week (2)'), findsOneWidget);
    await tap(tester, 'Low');
    expect(label('This week (1)'), findsOneWidget);
    await tap(tester, 'Low');
    await tap(tester, 'Reverse');
    expect(table(tester).visibleColumns[1].prop, 'high');
    await tap(tester, '↓');
    expect(table(tester).sortState?.ascending, isFalse);
    await tap(tester, '×');
    expect(table(tester).sortState, isNull);
    await show(tester, 'baseTableColumns');
    await tap(tester, 'Show zone');
    await tap(tester, 'Time first');
    await tap(tester, 'ID right');
    expect(table(tester).columnOrderKeys.first, 'time');
    expect(table(tester).columnVisibility['zone'], isTrue);
    expect(table(tester).columns[1].fixed?.name, 'right');
    await tap(tester, 'Reset');
    expect(table(tester).columnVisibility['zone'], isFalse);
  });

  testWidgets('本地稳定排序与服务端同值次序不同，必选排序不清空', (tester) async {
    await show(tester, 'baseTableSort');
    await tap(tester, 'Priority');
    expect(label('Local · desc · first: Test'), findsOneWidget);
    await tap(tester, 'Server');
    expect(label('Server · priority_id: desc · first: Fix'), findsOneWidget);
    await tap(tester, 'Required');
    await tap(tester, 'Priority');
    await tap(tester, 'Priority');
    expect(table(tester).sortState?.ascending, isFalse);
    await tap(tester, 'Optional');
    await tap(tester, 'Clear');
    expect(table(tester).data.first['task'], 'Pack');
  });

  testWidgets('固定、勾选、展开相互独立；代码排序不派发交互事件', (tester) async {
    await show(tester, 'baseTableRows');
    await tap(tester, 'Pick');
    await tap(tester, 'Details');
    await tap(tester, 'Pin');
    await tap(tester, 'All / none');
    expect(table(tester).pinnedRowKeys, {1});
    expect(table(tester).expandedRowKeys, {1});
    expect(table(tester).selectedRowKeys, {1, 2});
    await tap(tester, 'Reset');
    expect(table(tester).expandedRows, isEmpty);
    await show(tester, 'baseTableEvents', width: 510);
    await tap(tester, 'Sort in code');
    expect(label('Interact with the grid'), findsOneWidget);
    await tap(tester, 'Item');
    expect(label('sort name: false'), findsOneWidget);
  });

  testWidgets('表格持久化列宽但不保留行高，并能清除配置', (tester) async {
    final root = Directory.systemTemp.createTempSync('docs-table-');
    addTearDown(() => root.deleteSync(recursive: true));
    await IOOverrides.runZoned(() async {
      await show(tester, 'baseTableLayout');
      expect(table(tester).id, isNull);
      await tap(tester, 'Cache');
      expect(table(tester).id, 'docs.layout.parcels.v1');
      await tap(tester, 'Wider');
      await tap(tester, 'Taller');
      expect(table(tester).rowHeights[21], 52);
      await tap(tester, 'Reopen');
      expect(table(tester).columnWidths['id'], 110);
      expect(table(tester).rowHeights, isEmpty);
      await tap(tester, 'Forget');
      expect(table(tester).columnWidths, isEmpty);
      expect(table(tester).id, isNull);
    }, getCurrentDirectory: () => root);
  });

  testWidgets('空态随请求结果切换，回到数据时按业务键恢复选择', (tester) async {
    await show(tester, 'baseTableStates');
    await tap(tester, 'Pick all');
    await tap(tester, 'Load');
    expect(label('Loading…'), findsOneWidget);
    await tap(tester, 'Fail');
    expect(label('Request failed'), findsOneWidget);
    await tap(tester, 'Empty');
    expect(label('No matches'), findsOneWidget);
    expect(table(tester).selectedRows, isEmpty);
    await tap(tester, 'Data');
    expect(table(tester).selectedRows, hasLength(2));
    await tap(tester, 'In stock');
    expect(table(tester).selectedRowKeys, {'Bag'});
    await tap(tester, 'Flip bag');
    expect(table(tester).selectedRows, isEmpty);
  });

  testWidgets('表格皮肤、原始值和品牌密度示例可交互', (tester) async {
    await show(tester, 'baseTableTags');
    await tap(tester, 'Inspect time');
    expect(label('time = 93 (raw)'), findsOneWidget);
    await tap(tester, 'Wrap');
    expect(table(tester).columns[1].showOverflow, isFalse);
    await show(tester, 'baseTableSkin');
    await tap(tester, 'Local style');
    await tap(tester, 'Grid');
    expect(
      tester.state<TableState>(find.byType(Table)).style.gridLines,
      isFalse,
    );
    await show(tester, 'm2TableStyle');
    await tap(tester, 'Compact');
    expect(tester.state<TableState>(find.byType(Table)).style.rowHeight, 36);
  });

  testWidgets('输入规则、程序替换和不记录历史的重置', (tester) async {
    await show(tester, 'editInput');
    final editor = tester.state<EditableState>(find.byType(Editable));
    await tap(tester, 'Insert');
    expect(editor.text, '12');
    await tap(tester, 'Replace');
    expect(editor.text, 'a1234');
    expect(editor.selection.extentOffset, 1);
    await tap(tester, 'Undo');
    expect(editor.text, '12');
    await tap(tester, 'Reset');
    expect(editor.canUndo, isFalse);
    expect(editor.canRedo, isFalse);
  });

  testWidgets('只读、遮蔽和选择外观不依赖真实剪贴板', (tester) async {
    await show(tester, 'editActions');
    await tap(tester, 'Read only');
    expect(tester.widget<Editable>(find.byType(Editable)).readOnly, isTrue);
    await tap(tester, 'Disabled');
    expect(tester.widget<Editable>(find.byType(Editable)).disabled, isTrue);
    await show(tester, 'editClipboard');
    await tap(tester, 'All');
    await tap(tester, 'Mask');
    expect(
      tester.widget<Editable>(find.byType(Editable)).obscuringCharacter,
      '•',
    );
    await show(tester, 'editCaret');
    await tap(tester, 'Tools');
    await tap(tester, 'Fill lines');
    final field = tester.widget<Editable>(find.byType(Editable));
    expect(field.enabledMagnifier, isFalse);
    expect(field.selectionExtendToLineEnd, isFalse);
  });

  testWidgets('行定位与几何、语法高亮和换文档', (tester) async {
    await show(tester, 'editGeometry');
    await tap(tester, 'Line 12');
    await tap(tester, 'Reveal');
    final state = tester.state<EditableState>(find.byType(Editable));
    expect(state.rectAtOffset(state.text.length), isNotNull);
    await tap(tester, 'Measure');
    await show(tester, 'editSpans');
    final editor = tester.state<EditableState>(find.byType(Editable));
    final source = editor.text;
    await tap(tester, 'Plain text');
    expect(editor.text, source);
    await show(tester, 'editExtension');
    expect(label('2 lines · 20 units'), findsOneWidget);
    await tap(tester, 'Focus');
    expect(label('IME [0, 20)'), findsOneWidget);
    await tap(tester, 'Accent');
    await tap(tester, 'New note');
    await tap(tester, 'Undo');
    expect(label('New document · no undo'), findsOneWidget);
  });

  testWidgets('最小补丁和输入法的候选、取消、确认、撤销', (tester) async {
    await show(tester, 'editDocument');
    await tap(tester, 'Patch');
    expect(label('2     2.5'), findsOneWidget);
    await tap(tester, 'Export');
    expect(
      label('Exported 15 units · 4 lines\nLine 1: [4, 5) · LF 5'),
      findsOneWidget,
    );
    await show(tester, 'editIme');
    await tap(tester, 'Type abc');
    expect(label('ID: abc'), findsOneWidget);
    await tap(tester, 'Change');
    await tap(tester, 'Cancel');
    expect(label('ID: 7'), findsOneWidget);
    await tap(tester, 'Type abc');
    await tap(tester, 'Commit');
    expect(label('ID: ab'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(label('ID: 7'), findsOneWidget);
  });

  testWidgets('只改选区或亲和性不通知文本监听者', (tester) async {
    await show(tester, 'editSignals');
    await tap(tester, 'All');
    await tap(tester, 'Affinity');
    expect(label('All 2 · text 0\nupstream · selected: Ink'), findsOneWidget);
    await tap(tester, 'End');
    await tap(tester, 'Swap');
    expect(label('All 4 · text 1\ndownstream · selected: —'), findsOneWidget);
  });

  testWidgets('格式独立成步，连续输入共享历史；富文本能撤销清除格式', (tester) async {
    await show(tester, 'editHistory');
    await tap(tester, 'Insert');
    await tap(tester, 'Insert');
    await tap(tester, 'Bold');
    await tap(tester, 'Undo');
    expect(label('Abb'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(label('A'), findsOneWidget);
    await show(tester, 'winRichRuns');
    final state = tester.state<WinRichEditBoxState>(
      find.byType(WinRichEditBox),
    );
    expect(state.runs, hasLength(2));
    await tap(tester, 'All');
    await tap(tester, 'Clear style');
    expect(state.runs, isEmpty);
    await tap(tester, 'Undo');
    expect(state.runs, hasLength(2));
  });
}
