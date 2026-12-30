import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final key = GlobalKey<PopupState>();
  const target = SizedBox(key: ValueKey('target'), width: 48, height: 48);

  testWidgets('自定义数据面板仍通过空列表门禁，不建重复菜单；允许显式关闭默认动画', (tester) async {
    var entries = <MenuItem>[];
    var builds = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          transition: null,
          getMenus: () => entries,
          menuBuilder: (context, items) {
            builds++;
            expect(items.single.title, '导出');
            return const SizedBox(width: 120, height: 48);
          },
          child: target,
        ),
      ),
    );
    expect(tester.widget<Popup>(find.byType(Popup)).transition, isNull);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(builds, 0);
    entries = [const AndroidMenuItem(title: '导出')];
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(builds, greaterThan(0));
    expect(find.byType(Menu), findsNothing);
    expect(key.currentState!.geometry!.panelRect.size, const Size(120, 48));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('点击自定义菜单中的下拉按钮，Escape 逐次退出下拉和菜单', (tester) async {
    final dropdown = GlobalKey<PopupState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          builder: (_) => AndroidDropdown(
            popupKey: dropdown,
            builder: (_) => AndroidButton(child: '名称'),
            child: AndroidButton(focusNode: focus, onTap: (_) {}, child: '排序方式'),
          ),
          child: AndroidButton(child: '更多'),
        ),
      ),
    );
    await tester.tap(find.byType(AndroidButton), kind: .mouse);
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is AndroidButton && w.focusNode == focus), kind: .mouse);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(dropdown.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    expect(dropdown.currentState!.isOpen, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('动态数据门禁、先命令再关闭、默认 AndroidMenu 仅一层阴影且焦点恢复', (tester) async {
    var items = <MenuItem>[];
    final log = <String>[];
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          getMenus: () => items,
          onOpenChanged: (open) => log.add('$open'),
          child: Focus(focusNode: focus, autofocus: true, child: target),
        ),
      ),
    );
    expect(tester.widget<Popup>(find.byType(Popup)).transition, same(AndroidMenuTransitions.popupMenu));
    await tester.tapAt(tester.getCenter(find.byWidget(target)));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    final previous = FocusManager.instance.primaryFocus;
    items = [AndroidMenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => log.add('copy'))];
    await tester.tapAt(tester.getCenter(find.byWidget(target)));
    await tester.pumpAndSettle();
    expect(find.byType(AndroidMenu), findsOneWidget);
    expect(find.byType(AndroidCard), findsNothing);
    expect(tester.getSize(find.byType(Menu)).width, 196);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(log, ['true', 'copy', 'false']);
    expect(FocusManager.instance.primaryFocus, same(previous));
  });

  testWidgets('自定义内容默认包 M2 卡片，列表行 48 高；外壳和菜单内容共用一个元素', (tester) async {
    final contexts = <BuildContext>{};
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          builder: (context) {
            contexts.add(context);
            return Column(
              mainAxisSize: .min,
              children: [
                for (final title in ['编辑', '分享'])
                  AndroidListTile(leading: Icons.folder, title: title, onTap: (_) => Popup.of(context).close()),
              ],
            );
          },
          child: target,
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(find.byType(AndroidCard), findsOneWidget);
    expect(tester.widget<AndroidCard>(find.byType(AndroidCard)).style!.boxShadow, AndroidShadow.menu);
    for (final tile in find.byType(AndroidListTile).evaluate()) {
      final rect = tester.getRect(find.byWidget(tile.widget));
      final label = find.byWidgetPredicate((w) => w is Div && w.child == (tile.widget as AndroidListTile).title);
      expect(rect.height, 48);
      expect(tester.getRect(label).left - rect.left, 56);
    }
    final original = tester.element(find.byType(AndroidListTile).first);
    await tester.tap(find.byType(AndroidListTile).first);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 100));
    expect(tester.element(find.byType(AndroidListTile).first), same(original));
    await tester.pumpAndSettle();
    expect(contexts, hasLength(1));
  });

  testWidgets('全部方位含覆盖按基础几何定位，屏幕边缘翻转并保留 8 像素视口留白', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    for (final placement in PopupPlacement.values) {
      for (final overlap in [false, true]) {
        await tester.pumpWidget(
          AndroidTestHost.build(
            AndroidPopupMenu(
              popupKey: key,
              placement: placement,
              overlapTarget: overlap,
              builder: (_) => SizedBox(width: 120, height: 96),
              popupBuilder: (_, child) => child,
              child: target,
            ),
          ),
        );
        key.currentState!.open();
        await tester.pumpAndSettle();
        final g = key.currentState!.geometry!;
        expect(g.panelRect.left, greaterThanOrEqualTo(8));
        expect(g.panelRect.right, lessThanOrEqualTo(352));
        expect(g.panelRect.top, greaterThanOrEqualTo(8));
        expect(g.panelRect.bottom, lessThanOrEqualTo(712));
        expect(g.panelRect.size, Size(120, 96));
        if (placement == .center) expect(g.panelRect.center, tester.getCenter(find.byWidget(target)));
        key.currentState!.close();
        await tester.pumpAndSettle();
      }
    }
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox.expand(
          child: Div(
            style: Style(alignment: Alignment.bottomRight),
            child: AndroidPopupMenu(
              popupKey: key,
              placement: .bottomEnd,
              builder: (_) => SizedBox(width: 120, height: 96),
              popupBuilder: (_, child) => child,
              child: target,
            ),
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    final edge = key.currentState!.geometry!;
    expect(edge.direction, AxisDirection.up);
    expect(edge.panelRect.right, lessThanOrEqualTo(352));
    expect(edge.panelRect.bottom, lessThanOrEqualTo(712));
  });

  testWidgets('根弹层 Escape 和外部点击关闭，M2 主题捕获且自定义外壳可替换默认卡片', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          popupKey: key,
          builder: (_) => Div(key: ValueKey('body'), child: '正文'),
          popupBuilder: (_, child) => SizedBox(width: 140, child: child),
          child: target,
        ),
        brightness: .dark,
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(Div.of(tester.element(find.byKey(ValueKey('body')))).isDark, isTrue);
    expect(find.byType(AndroidCard), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
  });
}
