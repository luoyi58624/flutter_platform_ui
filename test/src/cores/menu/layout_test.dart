import 'dart:convert' show utf8;
import 'dart:ui' show SemanticsRole;

import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/icon/loader.dart' show IconLoader;
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  Widget host(List<ElMenuItem> items, [ElMenuStyle? style]) => WidgetsApp(
    color: Color(0xffffffff),
    builder: (context, child) => Overlay.wrap(
      child: ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ElMenu(
          items: items,
          style: style ?? ElComponentProvider.of(context).menuStyleBuilder(context),
        ),
      ),
    ),
  );

  testWidgets('有子菜单才显示默认箭头，显式后缀优先且不改变菜单宽度', (tester) async {
    IconLoader.debugReset(
      fetch: (_) async => utf8.encode(
        '<svg viewBox="0 0 16 16"><path d="M5 2L11 8L5 14Z"/></svg>',
      ),
    );
    addTearDown(IconLoader.debugReset);
    final children = [ElMenuItem(title: '名称')];
    final custom = Semantics(
      label: '装饰',
      child: ElView(style: ElStyle(width: 16, height: 16)),
    );
    final rows = find.byWidgetPredicate(
      (w) =>
          w is ElView && w.semantics?.properties.role == SemanticsRole.menuItem,
    );
    await tester.pumpWidget(host([ElMenuItem(title: '排序方式')]));
    await tester.pumpAndSettle();
    final width = tester.getSize(rows.first).width;
    expect(find.byType(ElIcon), findsNothing);
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '排序方式', children: children),
        ElMenuItem(title: '查看', children: children, trailing: custom),
        ElMenuItem(title: '撤销'),
        ElMenuItem(title: '刷新'),
      ]),
    );
    await tester.pumpAndSettle();
    final arrow = find.byType(ElIcon);
    expect(arrow, findsOneWidget);
    expect(
      tester.widget<ElIcon>(arrow).name,
      'fluent:chevron-right-16-regular',
    );
    expect(tester.getSize(arrow), Size.square(16));
    expect(tester.getSize(rows.first).width, width);
    for (final (index, suffix) in [(0, arrow), (1, find.byWidget(custom))]) {
      final row = tester.getRect(rows.at(index));
      final center = tester.getCenter(suffix);
      expect(center.dx, row.right - 12);
      // 像素对齐可能让后缀相对行中心偏移半个物理像素。
      final ratio = tester.view.devicePixelRatio;
      expect(
        center.dy * ratio,
        closeTo(row.center.dy * ratio, 0.5 + precisionErrorTolerance),
      );
    }
    expect(tester.getSemantics(rows.at(1)).getSemanticsData().label, '查看');
  }, variant: windows);

  testWidgets('最长标题和最长快捷键分别决定列宽，箭头和自定义后缀独立对齐', (tester) async {
    IconLoader.debugReset(
      fetch: (_) async => utf8.encode(
        '<svg viewBox="0 0 16 16"><path d="M5 2L11 8L5 14Z"/></svg>',
      ),
    );
    addTearDown(IconLoader.debugReset);
    const shortcut = 'Ctrl+Shift+Alt+F12';
    final custom = ElView(style: ElStyle(width: 16, height: 16));
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '另存为文档', shortcut: 'Ctrl+S', trailing: custom),
        ElMenuItem(
          title: '查看',
          shortcut: shortcut,
          children: [ElMenuItem(title: '大图标')],
        ),
        ElMenuItem(title: '撤销', shortcut: 'Ctrl+Z'),
      ]),
    );
    await tester.pumpAndSettle();
    Finder text(String value) =>
        find.byWidgetPredicate((w) => w is ElView && w.child == value);
    final column = tester.getRect(text(shortcut));
    double naturalWidth(String value) => tester
        .renderObject<RenderBox>(text(value))
        .getMaxIntrinsicWidth(double.infinity);
    expect(column.width, greaterThan(73));
    expect(tester.getSize(text('查看')).width, naturalWidth('另存为文档'));
    for (final name in ['Ctrl+S', 'Ctrl+Z']) {
      final rect = tester.getRect(text(name));
      expect(rect.left, column.left);
      expect(rect.right, column.right);
    }
    expect(tester.getRect(find.byType(ElIcon)).left, column.right);
    expect(tester.getRect(find.byWidget(custom)).left, column.right);
    expect(tester.getRect(text('查看')).right, column.left);
    tester.view.physicalSize = Size(180, 300) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(tester.getSize(text(shortcut)).width, lessThan(column.width));
    expect(tester.getSize(text('另存为文档')).width, greaterThan(0));
    expect(tester.getRect(find.byType(ElIcon)).right, lessThanOrEqualTo(180));
  }, variant: windows);

  testWidgets('菜单打开时快捷键列随内容增减，空白列不重复显示快捷键', (tester) async {
    Widget build(String? shortcut) => host([
      ElMenuItem(title: '打开所在文件夹'),
      ElMenuItem(title: '打开', shortcut: shortcut),
    ]);
    final rows = find.byWidgetPredicate(
      (w) =>
          w is ElView && w.semantics?.properties.role == SemanticsRole.menuItem,
    );
    await tester.pumpWidget(build(null));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus;
    expect(focused?.context, tester.element(rows.first));
    final initial = tester.getSize(rows.first);
    final titleWidth = tester.getSize(find.byType(ElText).first).width;
    const shortcut = 'Ctrl+Shift+Alt+Enter';
    await tester.pumpWidget(build(shortcut));
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, same(focused));
    expect(find.byType(IntrinsicWidth), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is ElView && w.child == shortcut),
      findsOneWidget,
    );
    expect(tester.getSize(rows.first).width, greaterThan(initial.width));
    expect(tester.getSize(find.byType(ElText).first).width, titleWidth);
    expect(tester.getSemantics(rows.first).getSemanticsData().label, '打开所在文件夹');
    expect(
      find.bySemanticsLabel(RegExp('Ctrl', caseSensitive: false)),
      findsOneWidget,
    );
    await tester.pumpWidget(build('F2'));
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, same(focused));
    expect(tester.getSize(rows.first), initial);
  }, variant: windows);

  testWidgets('按列和按行预留前后缀，更新样式后立即重新测量', (tester) async {
    final items = [
      ElMenuItem(title: 'A', leading: ElView(style: ElStyle(width: '100%', height: '100%'))),
      ElMenuItem(title: 'B', trailing: ElView(style: ElStyle(width: '100%', height: '100%'))),
    ];
    final style = ElMenuStyle(
      leadingStyle: ElStyle(width: 24, height: 24),
      trailingStyle: ElStyle(width: 12, height: 12),
      leadingGap: 6,
      itemStyle: ElStyle(padding: EdgeInsets.symmetric(horizontal: 8)),
    );
    await tester.pumpWidget(host(items, style));
    final labels = find.byType(ElText);
    expect(tester.getTopLeft(labels.first).dx, 38);
    expect(tester.getTopLeft(labels.last).dx, 38);
    final width = tester.getSize(find.byType(ElMenu)).width;
    await tester.pumpWidget(
      host(items, style.copyWith(leadingPolicy: ElMenuSlotPolicy.none)),
    );
    expect(tester.getTopLeft(labels.last).dx, 8);
    final textOnly = [ElMenuItem(title: 'A')];
    await tester.pumpWidget(host(textOnly, style));
    expect(tester.getTopLeft(labels.first).dx, 8);
    expect(tester.getSize(find.byType(ElMenu)).width, width - 42);
    await tester.pumpWidget(
      host(
        textOnly,
        style.copyWith(
          leadingPolicy: ElMenuSlotPolicy.always,
          trailingPolicy: ElMenuSlotPolicy.always,
          shortcutPolicy: ElMenuSlotPolicy.always,
          minShortcutWidth: 36,
        ),
      ),
    );
    expect(tester.getSize(find.byType(ElMenu)).width, width + 36);
  });
}
