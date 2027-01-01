import 'dart:ui' show SemanticsRole, ImageByteFormat;

import 'package:core_widgets/cores.dart' as core show Div, DivElement, Icon, Menu, Text, TouchActionScope;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

/// 命令的实际窗口环境，不装 MaterialApp、不注册全局命令。
Widget _host(Widget child, {bool win7 = false, bool dark = false, TextDirection direction = .ltr}) {
  Components.instance = WinComponents(win7: win7);
  return App(
    child: WidgetsApp(
      color: const Color(0xffffffff),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      builder: (_, navigator) => Directionality(
        textDirection: direction,
        child: ThemeModeProvider(
          data: .new(brightness: dark ? .dark : .light),
          child: navigator!,
        ),
      ),
      home: Center(child: child),
    ),
  );
}

Finder _title(String title) => find.byWidgetPredicate((w) => w is core.Text && w.data == title);
Finder _root(String title) => find.byWidgetPredicate((w) => w is core.Div && w.key == ValueKey<Object>(title));
Finder _row(String title) => find
    .ancestor(
      of: _title(title),
      matching: find.byWidgetPredicate((w) => w is core.Div && w.semantics?.properties.role == SemanticsRole.menuItem),
    )
    .first;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key, {LogicalKeyboardKey? modifier}) async {
  if (modifier != null) await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  if (modifier != null) await tester.sendKeyUpEvent(modifier);
  await tester.pumpAndSettle();
}

const _target = ColoredBox(key: ValueKey('anchor'), color: Color(0xffeeeeee), child: SizedBox(width: 48, height: 24));

void main() {
  final windows = TargetPlatformVariant({TargetPlatform.windows});
  final anchor = find.byKey(const ValueKey('anchor'));
  final menu = find.byType(core.Menu);
  Style panelStyle(WidgetTester t) => t
      .widget<core.Div>(
        find
            .descendant(
              of: menu,
              matching: find.byWidgetPredicate(
                (w) => w is core.Div && w.semantics?.properties.role == SemanticsRole.menu,
              ),
            )
            .first,
      )
      .style!;

  testWidgets('命令面板从显式中英文括号解析助记键；不会用普通标题的首字母执行命令', (t) async {
    final events = <String>[];
    await t.pumpWidget(
      _host(
        PopupMenu(
          menus: [
            MenuItem(
              title: '文件（f）',
              children: [MenuItem(title: '保存(1)', onPressed: () => events.add('保存'))],
            ),
            MenuItem(title: 'Open', onPressed: () => events.add('打开')),
            MenuItem(title: '全部提取(A)...', onPressed: () => events.add('提取')),
            MenuItem(title: '另存为（S）…', onPressed: () => events.add('另存为')),
            MenuItem(title: 'Annual (B).zip', onPressed: () => events.add('普通文件')),
            MenuItem(title: '关闭(C)', onPressed: () => events.add('关闭')),
          ],
          child: _target,
        ),
      ),
    );
    await t.tap(anchor);
    await t.pumpAndSettle();
    await _key(t, .keyO);
    await _key(t, .keyF, modifier: .controlLeft);
    expect(menu, findsOneWidget);
    await _key(t, .keyF);
    expect(menu, findsNWidgets(2));
    await _key(t, .keyC);
    expect(events, isEmpty);
    await _key(t, .digit1);
    expect(events, ['保存']);
    expect(menu, findsNothing);
    await _key(t, .keyC);
    expect(events, ['保存']);
    await t.tap(anchor);
    await t.pumpAndSettle();
    await _key(t, .keyB);
    expect(menu, findsOneWidget);
    await _key(t, .keyA);
    expect(events, ['保存', '提取']);
    await t.tap(anchor);
    await t.pumpAndSettle();
    await _key(t, .keyS);
    expect(events, ['保存', '提取', '另存为']);
  }, variant: windows);
  testWidgets('暗色自定义前后缀使用面板前景，行级图标色优先，不受宿主黑色图标主题干扰', (t) async {
    await t.pumpWidget(
      _host(
        const IconTheme(
          data: IconThemeData(color: Color(0xff000000)),
          child: Menu(
            items: [
              MenuItem(
                title: '收藏',
                leading: WinIcon(.favorite, key: ValueKey('favorite')),
              ),
              MenuItem(
                title: '移除',
                trailing: WinIcon(.delete, key: ValueKey('remove')),
                style: Style(iconColor: Color(0xffff5555)),
              ),
            ],
          ),
        ),
        dark: true,
      ),
    );
    await t.pumpAndSettle();
    Color icon(String value) {
      final finder = find.byKey(ValueKey(value));
      return t.widget<WinIcon>(finder).effectiveColor(t.element(finder));
    }

    expect(icon('favorite'), const Color(0xfff0f0f0));
    expect(icon('remove'), const Color(0xffff5555));
  }, variant: windows);
  for (final aero in [true, false]) {
    testWidgets('Win${aero ? 7 : 10} F10 加上箭头露出末项，退出后助记键重开回到首个命令', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(aero ? 320 : 840, 345);
      addTearDown(t.view.reset);
      final editor = FocusNode();
      addTearDown(editor.dispose);
      final actions = <int>[];
      await t.pumpWidget(
        _host(
          Column(
            children: [
              MenuBar(
                items: [
                  MenuItem(
                    title: '操作(F)',
                    children: [
                      for (var i = 0; i < 60; i++)
                        MenuItem(title: '命令 $i', disabled: i % 13 == 0, onPressed: () => actions.add(i)),
                    ],
                  ),
                ],
              ),
              const Spacer(),
              Input(focusNode: editor, autofocus: true),
            ],
          ),
          win7: aero,
        ),
      );
      await t.pumpAndSettle();
      await _key(t, LogicalKeyboardKey.f10);
      await _key(t, LogicalKeyboardKey.arrowUp);
      expect(_title('命令 59').hitTestable(), findsOneWidget);
      expect(_title('命令 1').hitTestable(), findsNothing);
      await _key(t, LogicalKeyboardKey.enter);
      await _key(t, LogicalKeyboardKey.escape);
      expect(editor.hasPrimaryFocus, isTrue);
      await _key(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      expect(_title('命令 1').hitTestable(), findsOneWidget);
      expect(_title('命令 59').hitTestable(), findsNothing);
      await _key(t, LogicalKeyboardKey.enter);
      expect(actions, [59, 1]);
    }, variant: windows);

    for (final dark in [true, false]) {
      testWidgets('Win${aero ? 7 : 10} ${dark ? '暗' : '亮'}色：菜单宽度、勾选、行高、三列对齐和禁用语义', (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _host(
            const Menu(
              items: [
                MenuItem.group(title: '分组'),
                MenuItem(title: '选中', selected: true),
                MenuItem(title: '复制', leading: SizedBox.square(dimension: 12), shortcut: Shortcut.copy),
                MenuItem.divider(),
                MenuItem(title: '不可用', disabled: true),
                MenuItem(
                  title: '更多',
                  children: [MenuItem(title: '导出')],
                ),
              ],
            ),
            win7: aero,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final panel = panelStyle(tester);
        expect(panel.gradient != null, aero);
        expect(
          panel.boxShadow,
          hasLength(
            aero
                ? 5
                : dark
                ? 1
                : 3,
          ),
        );
        expect(panel.color, Color(dark ? 0xfff0f0f0 : 0xff000000));
        expect(panel.bgColor, Color(aero ? (dark ? 0xff4b4b4b : 0xfff7f7f7) : (dark ? 0xff2b2b2b : 0xfff2f2f2)));
        final divider = find.descendant(
          of: menu,
          matching: find.byWidgetPredicate(
            (w) => w is core.Div && w.style?.width == '100%' && w.style?.height == (aero ? 2 : 1),
          ),
        );
        expect(divider, findsOneWidget);
        final style = tester.widget<core.Div>(_row('不可用')).style!;
        final disabled = style.onDisabled!;
        if (aero) {
          expect(disabled.opacity, .45);
        } else {
          expect(disabled.color, Color(dark ? 0xffa6a6a6 : 0xff6d6d6d));
          expect(disabled.opacity, isNull);
        }
        expect(style.onFocus!.gradient != null, aero);
        expect(style.onTap, isNotNull);
        expect(tester.getSize(menu).width, greaterThanOrEqualTo(160));
        expect(tester.getSize(_row('选中')).height, 22);
        expect(tester.widget<core.Div>(_row('选中')).semantics!.properties.selected, true);
        expect(tester.widget<core.Div>(_row('不可用')).semantics!.properties.onTap, isNull);
        expect(tester.getTopLeft(_title('复制')).dx, tester.getTopLeft(_title('不可用')).dx);
        expect(tester.getTopLeft(_title('选中')).dx, tester.getTopLeft(_title('更多')).dx);
        expect(find.descendant(of: _row('选中'), matching: find.byType(core.Icon)), findsOneWidget);
        expect(find.descendant(of: _row('更多'), matching: find.byType(core.Icon)), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: windows);
    }
  }

  testWidgets('Menu：鼠标悬停展开级联，禁用项不执行；进入子项后关闭整组一次', (tester) async {
    var picked = 0;
    var closed = 0;
    await tester.pumpWidget(
      _host(
        Menu(
          onClose: () => closed++,
          items: [
            MenuItem(title: '不可用', disabled: true, onPressed: () => picked += 100),
            MenuItem(
              title: '导出',
              children: [MenuItem(title: 'PDF', onPressed: () => picked++)],
            ),
          ],
        ),
        win7: true,
      ),
    );
    await tester.tap(_row('不可用'));
    await tester.pump();
    expect((picked, closed), (0, 0));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(2, 2));
    await mouse.moveTo(tester.getCenter(_row('导出')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_title('PDF'), findsNothing);
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    expect(_title('PDF'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(_row('PDF')));
    await tester.pump();
    await tester.tap(_row('PDF'));
    await tester.pumpAndSettle();
    expect((picked, closed), (1, 1));
    expect(menu, findsOneWidget);
  }, variant: windows);

  testWidgets('右下角的 PopupMenu：空列表不开、翻转避让、键盘执行和外部关闭', (tester) async {
    final popup = GlobalKey<PopupState>();
    final visible = <bool>[];
    var ready = false;
    var copied = 0;
    await tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.bottomRight,
          child: PopupMenu(
            popupKey: popup,
            getMenus: () => ready ? [MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => copied++)] : [],
            onOpenChanged: visible.add,
            viewportPadding: const EdgeInsets.all(9),
            child: _target,
          ),
        ),
        win7: true,
        dark: true,
      ),
    );
    await tester.tap(anchor);
    await tester.pumpAndSettle();
    expect(popup.currentState!.isOpen, false);
    ready = true;
    await tester.tap(anchor);
    await tester.pumpAndSettle();
    final panel = tester.getRect(menu);
    expect(panel.bottom, lessThanOrEqualTo(tester.getTopLeft(anchor).dy));
    expect(panel.right, lessThanOrEqualTo(tester.getSize(find.byType(WidgetsApp)).width - 9));
    expect(panelStyle(tester).bgColor, const Color(0xff4b4b4b));
    await _key(tester, LogicalKeyboardKey.keyC, modifier: LogicalKeyboardKey.controlLeft);
    expect(copied, 1);
    expect(menu, findsNothing);
    await tester.tap(anchor);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(visible, [true, false, true, false]);
    expect(copied, 1);
  }, variant: windows);

  testWidgets('关闭的右键菜单不订阅面板主题；空列表拒绝打开，下次按最新主题构建', (t) async {
    final dark = ValueNotifier(false);
    addTearDown(dark.dispose);
    final popup = GlobalKey<PopupState>();
    var items = const <MenuItem>[];
    var reads = 0;
    final opened = <bool>[];
    await t.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: dark,
          builder: (_, value, child) => ThemeModeProvider(
            data: ThemeModeData(brightness: value ? .dark : .light),
            child: child!,
          ),
          child: ContextMenu(
            popupKey: popup,
            getMenus: () {
              reads++;
              return items;
            },
            onOpenChanged: opened.add,
            child: _target,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final trigger = popup.currentState!.widget;
    dark.value = true;
    await t.pumpAndSettle();
    expect(popup.currentState!.widget, same(trigger));
    expect(reads, 0);

    await t.tap(anchor, kind: .mouse, buttons: kSecondaryMouseButton);
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(opened, isEmpty);
    items = const [MenuItem(title: '最新')];
    await t.tap(anchor, kind: .mouse, buttons: kSecondaryMouseButton);
    await t.pumpAndSettle();
    expect(_title('最新'), findsOneWidget);
    expect(panelStyle(t).bgColor, const Color(0xff2b2b2b));
    await _key(t, .escape);
    expect(opened, [true, false]);
  }, variant: windows);

  testWidgets('ContextMenu：右键跟随点击位置，Shift+F10 和菜单键只响应焦点后代', (tester) async {
    final popup = GlobalKey<PopupState>();
    final editor = FocusNode();
    addTearDown(editor.dispose);
    var activated = 0;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MenuBar(items: [MenuItem(title: '编辑(E)')]),
            ContextMenu(
              popupKey: popup,
              menus: [MenuItem(title: '命令', onPressed: () => activated++)],
              child: Focus(focusNode: editor, autofocus: true, child: _target),
            ),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    final point = tester.getCenter(anchor);
    await tester.tapAt(point, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(popup.currentState!.position, point);
    await tester.tap(_row('命令'));
    await tester.pumpAndSettle();
    expect((activated, popup.currentState!.isOpen), (1, false));
    editor.requestFocus();
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.f10, modifier: LogicalKeyboardKey.shiftLeft);
    expect(popup.currentState!.position, tester.getBottomRight(anchor));
    await _key(tester, LogicalKeyboardKey.escape);
    expect(popup.currentState!.isOpen, false);
    editor.requestFocus();
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.contextMenu);
    expect(popup.currentState!.isOpen, true);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(activated, 1);
  }, variant: windows);

  testWidgets('菜单栏：Alt/F10 进入与退出，括号助记符，跳过禁用项，方向键展开分支，逐层 Escape', (tester) async {
    final key = GlobalKey<MenuBarState>();
    final editor = FocusNode();
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MenuBar(
              key: key,
              items: const [
                MenuItem(title: '禁用', disabled: true),
                MenuItem(
                  title: '文件(F)',
                  children: [
                    MenuItem(
                      title: '另存为',
                      children: [MenuItem(title: 'PDF')],
                    ),
                  ],
                ),
                MenuItem(
                  title: 'Edit',
                  children: [MenuItem(title: '修改')],
                ),
              ],
            ),
            Focus(focusNode: editor, autofocus: true, child: _target),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(editor.hasPrimaryFocus, true);
    await _key(tester, LogicalKeyboardKey.keyF);
    expect(key.currentState!.openedKey, isNull);
    await _key(tester, LogicalKeyboardKey.f10);
    expect(tester.widget<core.Div>(_root('文件(F)')).focusNode!.hasPrimaryFocus, true);
    await _key(tester, LogicalKeyboardKey.f10);
    expect(editor.hasPrimaryFocus, true);
    await _key(tester, LogicalKeyboardKey.altLeft);
    expect(tester.widget<core.Div>(_root('文件(F)')).focusNode!.hasPrimaryFocus, true);
    await _key(tester, LogicalKeyboardKey.keyF);
    expect(key.currentState!.openedKey, '文件(F)');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_title('PDF'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(menu, findsOneWidget);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(menu, findsNothing);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(editor.hasPrimaryFocus, true);
    await _key(tester, LogicalKeyboardKey.keyE, modifier: LogicalKeyboardKey.altLeft);
    expect(key.currentState!.openedKey, 'Edit');
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(key.currentState!.openedKey, '文件(F)');
    await _key(tester, LogicalKeyboardKey.altLeft);
    expect(editor.hasPrimaryFocus, true);
    expect(key.currentState!.openedKey, isNull);
  }, variant: windows);

  testWidgets('多个实例的 Alt+助记符只分发一次；禁用、隐藏、局部作用域和组合键不抢焦点', (tester) async {
    final editor = FocusNode();
    addTearDown(editor.dispose);
    final actions = <String>[];
    MenuBar command(String value, {bool local = false, bool disabled = false}) => MenuBar(
      style: .new(
        vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: !local, accessKey: (_) => 'x')},
      ),
      disabled: disabled,

      items: [MenuItem(title: value, onPressed: () => actions.add(value))],
    );
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Offstage(child: command('隐藏')),
            command('禁用', disabled: true),
            command('局部', local: true),
            command('主要'),
            command('次要'),
            Focus(focusNode: editor, autofocus: true, child: _target),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.keyX, modifier: LogicalKeyboardKey.altLeft);
    await _key(tester, LogicalKeyboardKey.keyX, modifier: LogicalKeyboardKey.controlLeft);
    await _key(tester, LogicalKeyboardKey.keyZ, modifier: LogicalKeyboardKey.altLeft);
    expect(actions, ['主要']);
    expect(editor.hasPrimaryFocus, true);
  }, variant: windows);
  testWidgets('Aero 双线图标栏穿过组头、分隔线与空图标行，两种阅读方向逐像素连续', (tester) async {
    for (final direction in TextDirection.values) {
      final boundary = GlobalKey();
      await tester.pumpWidget(
        _host(
          RepaintBoundary(
            key: boundary,
            child: const Menu(
              autofocus: false,
              items: [
                MenuItem.group(title: '视图'),
                MenuItem(title: '详细信息', selected: true),
                MenuItem.divider(),
                MenuItem(title: '列表'),
              ],
            ),
          ),
          win7: true,
          direction: direction,
        ),
      );
      await tester.pumpAndSettle();
      final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(() => box.toImage());
      expect(image, isNotNull);
      final pixels = await tester.runAsync(() => image!.toByteData(format: ImageByteFormat.rawRgba));
      final width = image!.width;
      final height = image.height;
      image.dispose();
      int red(int column, int y) {
        final x = direction == .rtl ? width - column - 1 : column;
        return pixels!.getUint8(4 * (y * width + x));
      }

      for (var y = 3; y < height - 3; ++y) {
        expect(red(30, y), closeTo(0xbd, 1), reason: '纵向暗线断开');
        expect(red(31, y), closeTo(0xfd, 1), reason: '纵向高光断开');
      }
    }
  }, variant: windows);

  testWidgets('保持触发器实例，打开时原位更换 WinComponents 和主题，三类浮层均同步换肤且不关闭', (tester) async {
    const commands = [MenuItem(title: '刷新')];
    for (final host in <Widget>[
      const PopupMenu(menus: commands, child: _target),
      const ContextMenu(menus: commands, child: _target),
      const MenuBar(
        items: [MenuItem(title: '视图(V)', children: commands)],
      ),
    ]) {
      await tester.pumpWidget(_host(host));
      if (host is ContextMenu) {
        await tester.tap(anchor, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      } else {
        await tester.tap(host is MenuBar ? _root('视图(V)') : anchor);
      }
      await tester.pumpAndSettle();
      final panel = tester.element(menu);
      expect(panelStyle(tester).gradient, isNull);
      await tester.pumpWidget(_host(host, win7: true, dark: true));
      await tester.pumpAndSettle();
      expect(tester.element(menu), same(panel));
      final skin = panelStyle(tester);
      expect(skin.gradient, isNotNull);
      expect(skin.bgColor, const Color(0xff4b4b4b));
      await _key(tester, LogicalKeyboardKey.escape);
      expect(menu, findsNothing);
    }
  }, variant: windows);

  const branch = MenuItem(
    title: '查看',
    children: [
      MenuItem(
        title: '排序方式',
        children: [
          MenuItem(title: '名称'),
          MenuItem(title: '修改时间'),
        ],
      ),
      MenuItem(title: '详细信息'),
    ],
  );
  bool focused(WidgetTester t, String title) => t.element<core.DivElement>(_row(title)).focused;

  testWidgets('Alt 助记键从三级右键面板接管，不遗留旧命令，退出后返回原编辑器', (t) async {
    final editor = FocusNode();
    addTearDown(editor.dispose);
    final visible = <bool>[];
    await t.pumpWidget(
      _host(
        Column(
          mainAxisSize: .min,
          children: [
            const MenuBar(
              items: [
                MenuItem(
                  title: '文件(F)',
                  children: [MenuItem(title: '保存')],
                ),
                MenuItem(title: '视图(V)', children: [branch]),
                MenuItem(
                  title: '帮助(H)',
                  children: [MenuItem(title: '关于')],
                ),
              ],
            ),
            ContextMenu(
              onOpenChanged: visible.add,
              menus: const [branch],
              child: Focus(focusNode: editor, autofocus: true, child: _target),
            ),
          ],
        ),
        win7: true,
        direction: .rtl,
      ),
    );
    await t.pumpAndSettle();
    await _key(t, LogicalKeyboardKey.f10, modifier: LogicalKeyboardKey.shiftLeft);
    await _key(t, LogicalKeyboardKey.arrowDown);
    await _key(t, LogicalKeyboardKey.arrowLeft);
    await _key(t, LogicalKeyboardKey.arrowLeft);
    expect(menu, findsNWidgets(3));
    await _key(t, LogicalKeyboardKey.keyZ, modifier: LogicalKeyboardKey.altLeft);
    expect(visible, [true]);
    expect(focused(t, '名称'), isTrue);
    await _key(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
    expect(visible, [true, false]);
    expect(menu, findsOneWidget);
    expect(focused(t, '保存'), isTrue);
    // 同一个方向键在叶子上切换顶层，在分支上只下钻一级。
    await _key(t, LogicalKeyboardKey.arrowLeft);
    expect(focused(t, '查看'), isTrue);
    await _key(t, LogicalKeyboardKey.arrowLeft);
    expect(focused(t, '排序方式'), isTrue);
    await _key(t, LogicalKeyboardKey.arrowRight);
    expect(focused(t, '查看'), isTrue);
    await _key(t, LogicalKeyboardKey.arrowRight);
    expect(focused(t, '保存'), isTrue);
    await _key(t, LogicalKeyboardKey.escape);
    await _key(t, LogicalKeyboardKey.escape);
    expect(menu, findsNothing);
    expect(editor.hasPrimaryFocus, isTrue);
  }, variant: windows);

  testWidgets('F10 接管下拉命令并还原触发前的焦点', (t) async {
    final editor = FocusNode();
    addTearDown(editor.dispose);
    final popup = GlobalKey<PopupState>();
    await t.pumpWidget(
      _host(
        Column(
          mainAxisSize: .min,
          children: [
            const MenuBar(items: [MenuItem(title: '文件(F)')]),
            PopupMenu(
              popupKey: popup,
              menus: const [branch],
              child: Focus(focusNode: editor, autofocus: true, child: _target),
            ),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    popup.currentState!.open();
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    await _key(t, LogicalKeyboardKey.f10);
    expect(menu, findsNothing);
    expect(t.widget<core.Div>(_root('文件(F)')).focusNode!.hasPrimaryFocus, isTrue);
    await _key(t, LogicalKeyboardKey.escape);
    expect(editor.hasPrimaryFocus, isTrue);
  }, variant: windows);

  testWidgets('单独按 Alt 后命中顶级命令只执行一次，后续打字不再触发命令', (t) async {
    final editor = FocusNode();
    addTearDown(editor.dispose);
    var count = 0;
    await t.pumpWidget(
      _host(
        Column(
          mainAxisSize: .min,
          children: [
            MenuBar(
              items: [MenuItem(title: '保存(S)', onPressed: () => count++)],
            ),
            Focus(focusNode: editor, autofocus: true, child: _target),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    await _key(t, LogicalKeyboardKey.altLeft);
    await _key(t, LogicalKeyboardKey.keyS);
    await _key(t, LogicalKeyboardKey.keyS);
    expect(count, 1);
    expect(editor.hasPrimaryFocus, isTrue);
  }, variant: windows);

  for (final aero in [false, true]) {
    testWidgets('Win${aero ? 7 : 10} 窄屏右键三级菜单：触摸和鼠标都能用首行逐级返回，键盘与焦点同步', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 760);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var invoked = 0;
      var ready = false;
      await t.pumpWidget(
        _host(
          ContextMenu(
            getMenus: () =>
                ready ? [branch, MenuItem(title: '删除', shortcut: Shortcut.copy, onPressed: () => invoked++)] : [],
            child: Focus(focusNode: focus, autofocus: true, child: _target),
          ),
          win7: aero,
        ),
      );
      await t.pumpAndSettle();
      await _key(t, LogicalKeyboardKey.contextMenu);
      expect(menu, findsNothing);
      ready = true;
      await t.tap(anchor, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(find.descendant(of: menu, matching: find.byType(core.TouchActionScope)), findsOneWidget);
      expect(t.getSize(_row('查看')).height, greaterThanOrEqualTo(32));
      await t.tap(_row('查看'));
      await t.pumpAndSettle();
      expect(menu, findsNWidgets(2));
      await t.tap(_row('排序方式'), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(menu, findsNWidgets(3));
      expect(_title('排序方式').hitTestable(), findsOneWidget);
      expect(_row('删除').hitTestable(), findsNothing);
      final panel = t.getRect(menu.last);
      expect(panel.left, greaterThanOrEqualTo(4));
      expect(panel.right, lessThanOrEqualTo(316));
      await t.tap(_row('排序方式'));
      await t.pumpAndSettle();
      expect(menu, findsNWidgets(2));
      expect(focused(t, '排序方式'), isTrue);
      await t.tap(_row('查看'), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(menu, findsOneWidget);
      expect(focused(t, '查看'), isTrue);
      await _key(t, LogicalKeyboardKey.arrowRight);
      expect(focused(t, '排序方式'), isTrue);
      await _key(t, LogicalKeyboardKey.arrowRight);
      expect(focused(t, '名称'), isTrue);
      await _key(t, LogicalKeyboardKey.arrowLeft);
      expect(focused(t, '排序方式'), isTrue);
      await _key(t, LogicalKeyboardKey.escape);
      expect(focused(t, '查看'), isTrue);
      await _key(t, LogicalKeyboardKey.escape);
      expect(menu, findsNothing);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(invoked, 0);
      expect(t.takeException(), isNull);
    }, variant: windows);
  }

  testWidgets('窗口宽窄切换仅收起不适用的分支，不遗留浮层或打断根命令', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(860, 640);
    addTearDown(t.view.reset);
    await t.pumpWidget(_host(const PopupMenu(menus: [branch], child: _target)));
    await t.tap(anchor);
    await t.pumpAndSettle();
    final root = t.element(menu);
    for (final width in [860.0, 320.0, 860.0]) {
      t.view.physicalSize = Size(width, 640);
      await t.pumpAndSettle();
      expect(t.element(menu), same(root));
      expect(
        find.descendant(of: menu, matching: find.byType(core.TouchActionScope)),
        width > 320 ? findsNothing : findsOneWidget,
      );
      await t.tap(_row('查看'));
      await t.pumpAndSettle();
      expect(menu, findsNWidgets(2));
      expect(_row('排序方式').hitTestable(), findsOneWidget);
      if (width > 320) {
        final parent = t.getRect(menu.first), child = t.getRect(menu.last);
        expect(parent.intersect(child).width, lessThanOrEqualTo(2.1));
      }
      expect(t.takeException(), isNull);
    }
    await _key(t, LogicalKeyboardKey.escape);
    expect(menu, findsOneWidget);
    await _key(t, LogicalKeyboardKey.escape);
    expect(menu, findsNothing);
    expect(t.takeException(), isNull);
  }, variant: windows);

  testWidgets('窄屏菜单栏：助记键和左右键进入原位分支、Esc 最终返回先前输入焦点', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    final editor = FocusNode();
    addTearDown(editor.dispose);
    final key = GlobalKey<MenuBarState>();
    await t.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MenuBar(
              key: key,
              items: const [
                MenuItem(title: '视图(V)', children: [branch]),
              ],
            ),
            Focus(focusNode: editor, autofocus: true, child: _target),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    await _key(t, LogicalKeyboardKey.keyV, modifier: LogicalKeyboardKey.altLeft);
    expect(key.currentState!.openedKey, '视图(V)');
    expect(find.descendant(of: menu, matching: find.byType(core.TouchActionScope)), findsOneWidget);
    await _key(t, LogicalKeyboardKey.arrowRight);
    expect(focused(t, '排序方式'), isTrue);
    await _key(t, LogicalKeyboardKey.arrowLeft);
    expect(focused(t, '查看'), isTrue);
    await _key(t, LogicalKeyboardKey.escape);
    expect(menu, findsNothing);
    expect(key.currentState!.openedKey, isNull);
    await _key(t, LogicalKeyboardKey.escape);
    expect(editor.hasPrimaryFocus, isTrue);
    expect(t.takeException(), isNull);
  }, variant: windows);
}
