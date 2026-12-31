import 'package:core_widgets/cores.dart' show DivElement;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/src/examples/table.dart';
import 'package:android_ui/android_ui.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';

import 'support/evidence.dart';

void main() {
  testWidgets('项目成员：选择、切换宽度、角色和姓名修改、取消及排序保留', (tester) async {
    Widget page(double width) {
      Components.instance = const AndroidComponents();
      return App(
        child: WidgetsApp(
          color: const Color(0xffffffff),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          builder: (_, navigator) => navigator!,
          home: Center(
            child: SizedBox(width: width, child: const TableExample()),
          ),
        ),
      );
    }

    Finder label(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
    Finder control(String label) =>
        find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == label);
    Finder edit(String name) => find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '编辑$name');
    Finder action(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);
    Future<void> click(Finder f) async {
      await tester.tapAt(tester.getCenter(f));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(page(760));
    await tester.pumpAndSettle();
    final data = tester.widget<AndroidTable>(find.byType(AndroidTable)).controller;
    expect(data.selectedRowKeys, {2, 3});
    expect(data.sortState!.ascending, false);
    await click(control('选择行 2'));
    expect(data.selectedRowKeys, {2, 3, 4});
    await click(control('行详情 1'));
    expect(data.isExpanded(data.rowByKey(3)!), true);
    await tester.pumpWidget(page(328));
    await tester.pumpAndSettle();
    expect(label('项目角色'), findsNothing);
    expect(data.isExpanded(data.rowByKey(3)!), true);
    await click(control('行详情 1'));
    await click(edit('周言'));
    expect(find.byType(AndroidInput), findsOneWidget);
    tester.testTextInput.enterText('    ');
    await tester.pump();
    await click(action('保存'));
    expect(label('请输入姓名'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(AndroidInput)));
    await tester.pump();
    tester.testTextInput.enterText('陆小七');
    await tester.pump();
    await click(find.byType(AndroidSelect<String>));
    await click(find.byKey(const ValueKey('测试工程师')));
    await click(action('保存'));
    expect(data.rowByKey(3)!['name'], '陆小七');
    expect(data.rowByKey(3)!['role'], '测试工程师');
    expect(data.selectedRowKeys, {2, 3, 4});
    await click(edit('陆小七'));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '不保存',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 1, end: 3),
      ),
    );
    await tester.pump();
    expect(tester.state<InputState>(find.byType(AndroidInput)).isComposing, isTrue);
    await click(action('取消'));
    expect(data.rowByKey(3)!['name'], '陆小七');
    await click(label('待办'));
    expect(data.sortState!.ascending, true);
    await click(label('待办'));
    expect(data.sortState, isNull);
    await tester.pumpWidget(page(760));
    await tester.pumpAndSettle();
    expect(data.sortState, isNull);
    expect(label('项目角色'), findsOneWidget);
    expect(label('陆小七'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('筛选后修改待办重排；对话框期间刷新其他字段，保存不串行、不覆盖，改角色可移出筛选', (tester) async {
    final key = await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('table')), const Size(1240, 920));
    final data = tester.widget<AndroidTable>(find.byType(AndroidTable)).controller;
    final filter = find.byKey(const Key('developers-only'));
    final save = find.byWidgetPredicate((w) => w is Button && w.child == '保存');
    Finder edit(String name) => find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '编辑$name');
    Future<void> click(Finder f) async {
      await tester.tapAt(tester.getCenter(f));
      await tester.pumpAndSettle();
    }

    await click(filter);
    expect(data.data.map((row) => row['id']), [3, 4, 5]);
    expect(data.selectedRowKeys, {2, 3});
    expect(tester.getCenter(edit('周言')).dy, lessThan(tester.getCenter(edit('方远')).dy));
    await Evidence.save(tester, key, 'tbl-filtered');
    await click(edit('周言'));
    tester.testTextInput.enterText('  周明  ');
    await tester.pump();
    await click(find.byType(AndroidInputNumber));
    tester.testTextInput.enterText('1');
    await tester.pump();
    // 在确认前模拟收到最新行数据以及排序指令。未编辑的角色、其他记录的更改都应保留。
    data.data = [
      for (final row in data.data)
        if (row['id'] == 3) {...row, 'role': '服务端开发'} else if (row['id'] == 5) {...row, 'pending': 9} else row,
    ];
    data.sort('pending');
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'tbl-editor');
    await click(save);
    expect(data.rowByKey(3), containsPair('name', '周明'));
    expect(data.rowByKey(3), containsPair('pending', 1));
    expect(data.rowByKey(3), containsPair('role', '服务端开发'));
    expect(data.rowByKey(5), containsPair('pending', 9));
    expect(data.sortedRows(data.data).map((row) => row['id']), [3, 4, 5]);
    final pending = find.byWidgetPredicate((w) => w is Div && w.child == '待办');
    await click(pending);
    expect(data.sortState, isNull);
    await click(pending);
    expect(data.sortState!.ascending, isFalse);
    expect(tester.getCenter(edit('周明')).dy, greaterThan(tester.getCenter(edit('方远')).dy));
    await Evidence.save(tester, key, 'tbl-ranked');
    await click(edit('周明'));
    await click(find.byType(AndroidSelect<String>));
    await click(find.byKey(const ValueKey('测试工程师')));
    await click(save);
    expect(data.rowByKey(3), isNull);
    expect(data.selectedRows, isEmpty);
    expect(data.selectedRowKeys, {2, 3});
    await Evidence.save(tester, key, 'tbl-hidden');
    await click(filter);
    expect(data.data, hasLength(6));
    expect(data.rowByKey(3), containsPair('role', '测试工程师'));
    expect(data.rowByKey(3), containsPair('pending', 1));
    expect(data.rowByKey(5), containsPair('pending', 9));
    expect(data.selectedRows, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('超窄大字时编辑入口移到行详情，仍能打开真实对话框', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('table'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    final arrow = find.byElementPredicate(
      (e) => e is DivElement && e.renderObject.semantics?.properties.label == '行详情 1',
    );
    await tester.tapAt(tester.getCenter(arrow));
    await tester.pumpAndSettle();
    final edit = find.byKey(const ValueKey('edit-3'));
    expect(edit.hitTestable(), findsOneWidget);
    await Evidence.save(tester, key, 'm2-table-detail-large');
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.byType(AndroidInput), findsOneWidget);
    await Evidence.save(tester, key, 'm2-table-editor-large');
    expect(tester.takeException(), isNull);
  });
}
