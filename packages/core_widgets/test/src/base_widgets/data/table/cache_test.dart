import 'dart:io';

import 'package:core_widgets/base_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  setUpAll(() => root = Directory.systemTemp.createTempSync('table-config-'));
  tearDownAll(() => root.deleteSync(recursive: true));

  TableController open(String id) => .new(
    id: id,
    columns: const [.new(key: 'a', prop: 'a')],
  );

  test('待写配置可同步读取，最后一个控制器退出才关闭存储，重新打开以磁盘为准', () async {
    await IOOverrides.runZoned(() async {
      final first = open('shared')..setColumnWidth('a', 80);
      final second = open('shared');
      expect(second.columnWidths['a'], 80);
      first.dispose();
      await Future<void>.delayed(Duration.zero);
      second.setColumnWidth('a', 120);
      final third = open('shared');
      expect(third.columnWidths['a'], 120);
      second.dispose();
      third.dispose();

      final restored = open('shared');
      await Future<void>.delayed(Duration.zero);
      expect(restored.columnWidths['a'], 120);
      restored.dispose();
      File('${root.path}/el_ui_table/el_ui_tables.json').writeAsStringSync('{}');
      final empty = open('shared');
      await Future<void>.delayed(Duration.zero);
      expect(empty.columnWidths, isEmpty);
      empty.dispose();
    }, getCurrentDirectory: () => root);
  });

  test('存储不可用时只保留最近 64 张表的修改，恢复存储后按最后一次操作提交', () async {
    await IOOverrides.runZoned(() async {
      final dir = Directory('${root.path}/el_ui_table')..createSync();
      final file = File('${dir.path}/el_ui_tables.json')..writeAsStringSync('invalid');
      for (var i = 0; i < 65; i++) {
        open('t$i')
          ..setColumnWidth('a', 100 + i.toDouble())
          ..dispose();
      }
      await Future<void>.delayed(Duration.zero);
      final oldest = open('t0');
      final newest = open('t64');
      expect(oldest.columnWidths, isEmpty);
      expect(newest.columnWidths['a'], 164);
      newest.clearCachedConfiguration();
      oldest.dispose();
      newest.dispose();
      file.writeAsStringSync('{}');
      await Future<void>.delayed(Duration.zero);
      final cleared = open('t64');
      final kept = open('t1');
      await Future<void>.delayed(Duration.zero);
      expect(cleared.columnWidths, isEmpty);
      expect(kept.columnWidths['a'], 101);
      cleared.dispose();
      kept.dispose();
    }, getCurrentDirectory: () => root);
  });

  test('已取消固定的列与同名列在恢复顺序后仍保留，换身份不覆盖另一张表', () async {
    await IOOverrides.runZoned(() async {
      TableController create(String? id) => .new(
        id: id,
        columns: const [
          .new(key: 'start', prop: 'name', fixed: .left),
          .new(prop: 'a'),
          .new(prop: 'a', fixed: .right),
        ],
      );
      final first = create('pins');
      first.setColumnFixed('start', null);
      first.setColumnWidth('start', 75);
      await Future<void>.delayed(Duration.zero);
      first.dispose();
      final next = create(null);
      next.id = 'pins';
      await Future<void>.delayed(Duration.zero);
      expect(next.columns, hasLength(3));
      expect(next.columns.first.fixed, isNull);
      expect(next.columns.last.fixed, TableColumnFixed.right);
      expect(next.columnWidths['start'], 75);
      next.id = 'other';
      next.setColumnWidth('start', 115);
      next.id = null;
      next.dispose();
      final restored = create('pins');
      await Future<void>.delayed(Duration.zero);
      expect(restored.columnWidths['start'], 75);
      restored.dispose();
    }, getCurrentDirectory: () => root);
  });
}
