import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => WidgetsApp(
    color: Color(0xffffffff),
    builder: (_, _) => Overlay.wrap(
      child: ElView(
        style: ElStyle(alignment: .center),
        child: child,
      ),
    ),
  );

  Finder label(String value) => find.byWidgetPredicate((w) => w is ElText && w.data == value);

  testWidgets('子菜单按分支覆盖样式，以自身内边距对齐首行，不影响同级菜单', (tester) async {
    const style = ElMenuStyle(
      style: ElStyle(width: 248, fontSize: 13, padding: EdgeInsets.all(5)),
      itemStyle: ElStyle(height: 26, alignment: Alignment.centerLeft),
      leadingGap: 10,
      submenuOffset: Offset(4, 0),
    );
    await tester.pumpWidget(
      host(
        const ElMenu(
          style: style,
          items: [
            ElMenuItem(
              title: '打开方式',
              submenuStyle: ElMenuStyle(
                style: ElStyle(width: 180, fontSize: 12, padding: EdgeInsets.all(8)),
                leadingPolicy: .none,
              ),
              children: [
                ElMenuItem(title: '预览', leading: SizedBox.square(dimension: 16)),
                ElMenuItem(title: '其他'),
              ],
            ),
            ElMenuItem(
              title: '共享',
              children: [ElMenuItem(title: '邮件')],
            ),
          ],
        ),
      ),
    );
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    final panels = find.byType(ElMenu);
    final root = tester.getRect(panels.first);
    final sub = tester.getRect(panels.last);
    expect(root.width, 248);
    expect(sub.size, const Size(180, 68));
    expect(sub.left - root.right, 4);
    expect(sub.top + 8, root.top + 5);
    expect(tester.getTopLeft(label('其他')).dx, sub.left + 8);
    expect(tester.getTopLeft(label('预览')).dx, sub.left + 8 + 16 + 10);
    expect(tester.widget<ElMenu>(panels.last).style.style?.fontSize, 12);

    await tester.tap(label('共享'));
    await tester.pumpAndSettle();
    expect(label('邮件'), findsOneWidget);
    expect(tester.getSize(panels.last).width, 248);
    expect(tester.widget<ElMenu>(panels.last).style, style);
  });

  testWidgets('面板显式宽度撑满内容区，切换回 auto 或仅设上下限时按内容定宽', (tester) async {
    Future<void> check(ElStyle style, double width) async {
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 400,
            child: Center(
              child: ElMenu(
                style: ElMenuStyle(style: style.copyWith(padding: const EdgeInsets.all(5))),
                items: const [
                  ElMenuItem(title: SizedBox(width: 60, height: 16)),
                  ElMenuItem.divider(),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(ElMenu)).width, width);
      expect(tester.getSize(find.byType(ElScroll)).width, width - 10);
    }

    await check(const ElStyle(width: 248), 248);
    await check(const ElStyle(maxWidth: 248), 70);
    await check(const ElStyle(width: '50%'), 200);
    await check(const ElStyle(width: 'auto'), 70);
    await check(const ElStyle(minWidth: 120), 120);
    await check(const ElStyle(maxWidth: 50), 50);
  });

  testWidgets('定宽菜单跳过标题固有宽度测量，窄面板仍为标题保留 24', (tester) async {
    // LayoutBuilder 不支持固有尺寸查询，定宽菜单应直接以快捷键列之外的剩余宽度布局它。
    final title = LayoutBuilder(builder: (_, _) => const SizedBox(height: 16));
    await tester.pumpWidget(
      host(
        ElMenu(
          style: const ElMenuStyle(
            style: ElStyle(width: 120, padding: EdgeInsets.all(5)),
            itemStyle: ElStyle(padding: EdgeInsets.symmetric(horizontal: 10)),
            minShortcutWidth: 100,
          ),
          items: [ElMenuItem(title: title, shortcut: ElShortcut.copy, trailing: '›')],
        ),
      ),
    );
    expect(tester.getSize(find.byWidget(title)).width, 24);
    final shortcut = find.byWidgetPredicate((w) => w is ElView && w.child == ElShortcut.copy.label);
    expect(tester.getSize(shortcut).width, 50);
  });

  testWidgets('独立菜单能展开子菜单，选择后只收起子菜单', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        ElMenu(
          items: [
            ElMenuItem(
              title: '文件',
              children: [ElMenuItem(title: '打开', onPressed: () => calls++)],
            ),
          ],
        ),
      ),
    );
    await tester.tap(label('文件'));
    await tester.pumpAndSettle();
    await tester.tap(label('打开'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(label('文件'), findsOneWidget);
    expect(label('打开'), findsNothing);
    await tester.pumpWidget(host(ElMenu(items: [])));
    expect(find.byType(ElText), findsNothing);
  });

  testWidgets('锚点弹窗中的子项先请求关闭再执行命令，点击子面板属于内部操作', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      host(
        ElPopup(
          key: popup,
          placement: .bottomStart,
          dismissOn: {.outsidePress},
          builder: (context) => ElMenu(
            onClose: () {
              events.add('请求关闭');
              ElPopup.of(context).close();
            },
            items: [
              ElMenuItem(
                title: '文件',
                children: [ElMenuItem(title: '打开', onPressed: () => events.add('命令'))],
              ),
            ],
          ),
          child: ElView(style: ElStyle(width: 80, height: 30)),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(label('文件'));
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(tester.getCenter(label('打开')));
    await tester.pump();
    expect(popup.currentState!.isOpen, isTrue);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(events, ['请求关闭', '命令']);
    expect(find.byType(ElMenu), findsNothing);
  });

  testWidgets('左右键优先处理子菜单，未处理的方向交还外层，Esc 只请求关闭一次', (tester) async {
    final keys = <LogicalKeyboardKey>[];
    var closed = 0;
    await tester.pumpWidget(
      host(
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) keys.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: ElMenu(
            onClose: () => closed++,
            items: [
              ElMenuItem(
                title: '文件',
                children: [ElMenuItem(title: '打开')],
              ),
              ElMenuItem(title: '编辑'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowRight);
    expect(label('打开'), findsOneWidget);
    await key(LogicalKeyboardKey.arrowLeft);
    expect(label('打开'), findsNothing);
    expect(keys, isEmpty);
    await key(LogicalKeyboardKey.arrowLeft);
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowRight);
    expect(keys, [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]);
    await key(LogicalKeyboardKey.escape);
    expect(closed, 1);
  });
}
