import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Widget host(Widget child) => App(
    child: ElTestApp(
      home: Center(child: SizedBox(width: 320, child: child)),
    ),
  );
  Finder root(String name) => find.byWidgetPredicate((w) => w is Div && w.key == ValueKey<Object>(name));

  testWidgets('可见根项的业务键每次配置只解析一次，移焦和开合不重复扫描；更新后使用新命令', (t) async {
    final bar = GlobalKey<MenuBarState>();
    final reads = <Object?>[];
    final calls = <int>[];
    final roots = <MenuItem>[
      const .group(title: '标题'),
      const .new(title: '已禁用', disabled: true, style: .new()),
      const .divider(),
      const .new(
        title: '文件',
        children: [.new(title: '新建')],
      ),
      .new(title: '命令', onPressed: () => calls.add(1)),
    ];
    Widget scene() => host(
      MenuBar(
        key: bar,
        itemKey: (item) {
          reads.add(item.title);
          return item.title!;
        },
        items: roots,
      ),
    );
    await t.pumpWidget(scene());
    expect(t.widget<Div>(root('已禁用')).style?.padding, isNull);
    final state = bar.currentState!;
    state.focusItem('文件');
    await t.pumpAndSettle();
    state.open('文件');
    await t.pumpAndSettle();
    expect(state.openedKey, '文件');
    expect(t.widget<Div>(root('文件')).style?.color, const Color(0xff2861dd));
    state.close();
    await t.pumpAndSettle();
    expect(reads, ['已禁用', '文件', '命令']);
    reads.clear();
    roots[4] = .new(title: '命令', onPressed: () => calls.add(2));
    await t.pumpWidget(scene());
    await t.tap(root('命令'));
    await t.pumpAndSettle();
    expect(calls, [2]);
    expect(reads, ['已禁用', '文件', '命令']);
  });

  testWidgets('顶层菜单显式合并预设，菜单栏与分支样式按层覆盖', (tester) async {
    final key = GlobalKey<MenuBarState>();
    await tester.pumpWidget(
      host(
        MenuBar(
          key: key,
          style: .new(
            vars: {
              Tokens.menu: const MenuStyle(style: Style(bgColor: Color(0xff331144), width: 180))
                  .merge(const MenuStyle(style: Style(width: 200, minHeight: 52))),
            },
          ),
          items: [
            MenuItem(
              title: '文件',
              submenuStyle: const MenuStyle(style: Style(width: 220)),
              children: [MenuItem(title: '保存')],
            ),
          ],
        ),
      ),
    );
    key.currentState!.open('文件');
    await tester.pumpAndSettle();
    final style = tester.widget<Menu>(find.byType(Menu)).style.style!;
    expect(style.bgColor, const Color(0xff331144));
    expect(style.minHeight, 52);
    expect(style.width, 220);
  });

  testWidgets('菜单栏跨帧进入首项保留键盘来源，鼠标展开同一项不亮环', (tester) async {
    const ring = Color(0xff357aff);
    await tester.pumpWidget(
      host(
        MenuBar(
          autofocus: true,
          items: [
            MenuItem(
              title: 'File',
              children: [
                MenuItem(
                  title: 'New',
                  style: const Style(onFocusVisible: Style(bgColor: ring)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Color? background() => (FocusManager.instance.primaryFocus!.context!.findRenderObject()! as RenderDiv)
        .committedResolvedStyle
        .box
        .bgColor;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(background(), ring);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(root('File'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, isNot(same(tester.widget<Div>(root('File')).focusNode)));
    expect(background(), isNot(ring));
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('长菜单从末项进入时露出可执行行，再次向下展开回到首项', (tester) async {
    final commands = <int>[];
    Finder command(int i) => find.byWidgetPredicate((widget) => widget is Text && widget.data == 'Command $i');
    await tester.pumpWidget(
      host(
        MenuBar(
          autofocus: true,
          items: [
            MenuItem(
              title: 'File',
              children: [
                for (var i = 0; i < 40; i++)
                  MenuItem(
                    title: 'Command $i',
                    style: const Style(height: 32),
                    disabled: i == 0 || i == 39,
                    onPressed: () => commands.add(i),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (key, visible, hidden) in [(LogicalKeyboardKey.arrowUp, 38, 1), (LogicalKeyboardKey.arrowDown, 1, 38)]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(command(visible).hitTestable(), findsOneWidget);
      expect(command(hidden).hitTestable(), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(commands.last, visible);
    }
    expect(commands, [38, 1]);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('单 Tab 入口/左右跳禁用/首尾，点击切换不重开，上下进入面板与 Escape/Tab 退出', (tester) async {
    final key = GlobalKey<MenuBarState>();
    final after = FocusNode();
    addTearDown(after.dispose);
    final log = <String>[];
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: .min,
          children: [
            MenuBar(
              key: key,
              autofocus: true,
              items: [
                MenuItem(
                  title: 'File',
                  children: [
                    MenuItem(title: 'New', onPressed: () => log.add('new')),
                    MenuItem(title: 'Hidden', disabled: true),
                    MenuItem(title: 'Open', onPressed: () => log.add('open')),
                  ],
                ),
                MenuItem(title: 'Disabled', disabled: true),
                MenuItem(
                  title: 'View',
                  children: [MenuItem(title: 'Zoom')],
                ),
              ],
            ),
            Button(focusNode: after, onTap: (_) {}, child: 'after'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    FocusNode node(String label) => tester.widget<Div>(root(label)).focusNode!;
    expect(node('File').hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(node('View').hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, 'File');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, 'File');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    expect(node('File').hasPrimaryFocus, true);
    await tester.tap(root('File'));
    await tester.pumpAndSettle();
    await tester.tap(root('File'));
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    key.currentState!.focusItem('File');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['open']);
    key.currentState!.open('File');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, 'View');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    expect(after.hasPrimaryFocus, true);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('快捷键覆盖完整逻辑树但不全局注册，禁用祖先占位；命令指定的新焦点不被抢回', (tester) async {
    final key = GlobalKey<MenuBarState>();
    final editor = FocusNode();
    addTearDown(editor.dispose);
    var saves = 0, blocked = 0;
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: .min,
          children: [
            MenuBar(
              key: key,
              autofocus: true,
              items: [
                MenuItem(
                  title: 'File',
                  children: [
                    MenuItem(
                      title: 'Save',
                      shortcut: Shortcut.save,
                      onPressed: () {
                        saves++;
                        editor.requestFocus();
                      },
                    ),
                  ],
                ),
                MenuItem(
                  title: 'Locked',
                  disabled: true,
                  children: [MenuItem(title: 'Copy', shortcut: Shortcut.copy, onPressed: () => blocked++)],
                ),
              ],
            ),
            Input(focusNode: editor),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> chord(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await chord(LogicalKeyboardKey.keyC);
    expect(blocked, 0);
    key.currentState!.open('File');
    await tester.pumpAndSettle();
    await chord(LogicalKeyboardKey.keyS);
    expect(saves, 1);
    expect(editor.hasPrimaryFocus, true);
    await chord(LogicalKeyboardKey.keyS);
    expect(saves, 1);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('开启后悬停切换/外部关闭，重排保留根焦点，数据删除和禁用撤销面板，旧回调不能激活', (tester) async {
    final key = GlobalKey<MenuBarState>();
    final file = MenuItem(
      title: 'File',
      children: [MenuItem(title: 'New')],
    );
    final view = MenuItem(
      title: 'View',
      children: [MenuItem(title: 'Zoom')],
    );
    Widget scene(List<MenuItem> items, {bool disabled = false}) =>
        host(MenuBar(key: key, items: items, disabled: disabled));
    await tester.pumpWidget(scene([file, view]));
    key.currentState!.focusItem('File');
    await tester.pumpAndSettle();
    final node = tester.widget<Div>(root('File')).focusNode!;
    await tester.pumpWidget(scene([view, file]));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(root('File')).focusNode, same(node));
    expect(node.hasPrimaryFocus, true);
    key.currentState!.open('File');
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset(1, 1));
    await mouse.moveTo(tester.getCenter(root('View')));
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, 'View');
    final stale = tester.widget<Div>(root('View')).semantics!.properties.onTap!;
    await tester.pumpWidget(scene([file]));
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    stale();
    await tester.pumpWidget(scene([file], disabled: true));
    key.currentState!.open('File');
    await tester.pumpAndSettle();
    expect(key.currentState!.openedKey, isNull);
    await mouse.removePointer();
    await tester.pumpWidget(host(SizedBox()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));
}
