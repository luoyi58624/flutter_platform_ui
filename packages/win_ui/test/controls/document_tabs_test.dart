import 'dart:ui' show SemanticsRole;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  late List<int> order;
  late int current;
  late StateSetter update;
  setUp(() {
    order = [1, 2, 3, 4];
    current = 2;
  });
  Widget host({double width = 754, bool rtl = false}) => WidgetsApp(
    color: const Color(0xff0078d4),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) =>
        PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: ThemeModeProvider(
      data: const ThemeModeData(brightness: .light),
      child: ComponentProvider(
        components: const WinComponents(),
        child: Directionality(
          textDirection: rtl ? .rtl : .ltr,
          child: Center(
            child: SizedBox(
              width: width,
              child: StatefulBuilder(
                builder: (context, refresh) {
                  update = refresh;
                  return WinDocumentTabs<int>(
                    value: current,
                    autofocus: true,
                    tabs: [for (final id in order) TabItem(value: id, label: '文档$id', child: Text('正文$id'))],
                    onChanged: (id) => refresh(() => current = id),
                    onAdd: () => refresh(() {
                      current = order.last + 1;
                      order.add(current);
                    }),
                    onClose: (id) => refresh(() {
                      order.remove(id);
                      if (current == id) current = order.first;
                    }),
                    onReorder: (id, index) => refresh(() {
                      order.remove(id);
                      order.insert(index, id);
                    }),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Finder close(int id) => find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '关闭 文档$id');
  Finder add() => find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '新建标签页');
  for (final rtl in [false, true]) {
    testWidgets('文档页签键盘切换和中键关闭互不误触，关闭未选中文档保留正文，rtl=$rtl', (t) async {
      await t.pumpWidget(host(rtl: rtl));
      await t.pumpAndSettle();
      expect(find.text('正文2'), findsOne);
      await t.sendKeyEvent(rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(current, 2);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(current, 3);
      final kept = t.element(find.text('正文3'));
      final target = t.getCenter(close(2)) + Offset(rtl ? 62 : -62, 0);
      await t.tapAt(target, kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(current, 2);
      await t.tapAt(t.getCenter(close(3)) + Offset(rtl ? 62 : -62, 0), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(current, 3);
      await t.tap(close(1), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(order, [2, 3, 4]);
      final point = t.getCenter(close(4)) + Offset(rtl ? 65 : -65, 0);
      await t.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kMiddleMouseButton);
      await t.pumpAndSettle();
      expect(order, [2, 3]);
      expect(current, 3);
      expect(t.element(find.text('正文3')), same(kept));
      await t.tap(add());
      await t.pumpAndSettle();
      expect(current, 4);
      expect(find.text('正文4'), findsOne);
    });
  }
  testWidgets('文档页签在读屏树中每项只出现一次，读屏可切换，关闭操作保留在页签上', (t) async {
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    for (final id in order) {
      final target = find.semantics.byLabel('文档$id');
      expect(target, findsOne);
      final data = target.evaluate().single.getSemanticsData();
      expect(data.role, SemanticsRole.tab);
      expect(data.hasAction(.customAction), isTrue);
    }
    t.semantics.tap(find.semantics.byLabel('文档3'));
    await t.pumpAndSettle();
    expect(current, 3);
    expect(find.text('正文3'), findsOne);
  });

  testWidgets('不足一页宽时折叠为可切换和关闭的标题菜单，放大后保留同一份正文', (t) async {
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    final old = t.element(find.text('正文2'));
    await t.pumpWidget(host(width: 140));
    await t.pumpAndSettle();
    final picker = find.byWidgetPredicate((w) => w is WinMenuButton && w.tooltip == '选择标签页');
    expect(picker, findsOne);
    final items = t.widget<WinMenuButton>(picker).items;
    expect(items.firstWhere((item) => item.selected).title, '文档2');
    items[2].onPressed!();
    await t.pumpAndSettle();
    expect(current, 3);
    t.widget<WinMenuButton>(picker).items.last.onPressed!();
    await t.pumpAndSettle();
    expect(order, [1, 2, 4]);
    update(() => current = 2);
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    expect(t.element(find.text('正文2')), same(old));
  });

  testWidgets('窄屏溢出时揭示新标签，替换控件宽度保留选中；拖动按最终索引排序', (t) async {
    await t.pumpWidget(host(width: 320));
    await t.pumpAndSettle();
    await t.tap(add());
    await t.pumpAndSettle();
    expect(close(5).hitTestable(), findsOne);
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    update(() => current = 1);
    await t.pumpAndSettle();
    Offset label(int i) => t.getCenter(close(i)) - const Offset(60, 0);
    final first = label(1), last = label(3);
    final pointer = await t.startGesture(first, kind: PointerDeviceKind.mouse);
    await pointer.moveBy(const Offset(20, 0));
    await t.pump();
    await pointer.moveTo(last);
    await t.pump();
    await pointer.up();
    await t.pumpAndSettle();
    expect(order, [2, 3, 1, 4, 5]);
    expect(current, 1);
  });
}
