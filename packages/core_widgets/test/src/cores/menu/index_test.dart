import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class const _Menus(final bool desktop, {final bool decorate = false}) extends Components {
  @override
  MenuState createMenuState() => _TestMenuState();
}

class _TestMenuState extends MenuState {
  _Menus get _preset => Components.instance as _Menus;

  @override
  bool get desktop => _preset.desktop;

  @override
  Widget decorateItem(MenuItem item, Div row) => _preset.decorate ? RepaintBoundary(child: row) : row;
}

void main() {
  setUp(() {
    final original = Components.instance;
    addTearDown(() => Components.instance = original);
  });
  Widget host(Widget child) => WidgetsApp(
    color: Color(0xffffffff),
    builder: (_, _) => Overlay.wrap(
      child: Div(
        style: Style(alignment: .center),
        child: child,
      ),
    ),
  );

  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);

  testWidgets('行外装饰可以添加渲染节点，语义激活仍使用行内真实焦点与锚点', (tester) async {
    for (final desktop in [true, false]) {
      Components.instance = _Menus(desktop, decorate: true);
      await tester.pumpWidget(
        host(
          Menu(
            items: [
              MenuItem(
                title: '文件',
                children: [MenuItem(title: '保存')],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.expanded == false);
      tester.widget<Div>(row).semantics!.properties.onTap!();
      await tester.pumpAndSettle();
      expect(find.byType(Menu), findsNWidgets(2));
      expect(label('保存'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('触屏菜单首尾留白不改变分割线厚度，仅指定颜色时仍有一像素线高', (tester) async {
    await tester.pumpWidget(
      host(
        Menu(
          style: MenuStyle(
            style: Style(width: 120, padding: EdgeInsets.only(top: 4, bottom: 6)),
            itemStyle: Style(height: 42),
            dividerStyle: Style(bgColor: Color(0xff123456)),
          ),
          items: [
            MenuItem.divider(),
            MenuItem(title: '复制'),
            MenuItem.divider(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byType(Menu));
    final lines = find.byWidgetPredicate((w) => w is Div && w.style?.height == 1 && w.style?.width == '100%');
    expect(lines, findsNWidgets(2));
    expect(tester.getRect(lines.first), Rect.fromLTWH(panel.left, panel.top + 4, 120, 1));
    expect(tester.getRect(lines.last), Rect.fromLTWH(panel.left, panel.bottom - 7, 120, 1));
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('自动聚焦从指定项开始，方向键跳过禁用项', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        Menu(
          items: [
            MenuItem(title: '甲', onPressed: () => calls.add('甲')),
            MenuItem(title: '乙', autofocus: true, onPressed: () => calls.add('乙')),
            const MenuItem(title: '丙', disabled: true),
            MenuItem(title: '丁', onPressed: () => calls.add('丁')),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, ['乙', '丁']);
  });

  testWidgets('切到触屏时取消桌面端尚未到期的悬停展开', (tester) async {
    Menu menu() => .new(
      items: [
        MenuItem(
          title: '更多',
          children: [MenuItem(title: '预览')],
        ),
      ],
    );
    Widget page(bool desktop) {
      Components.instance = _Menus(desktop);
      return host(menu());
    }

    await tester.pumpWidget(page(true));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(label('更多')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(page(false));
    await tester.pump(Menu.defaultHoverIntent.openDelay);
    expect(label('预览'), findsNothing);
  });

  testWidgets('切换交互预设时卸载旧分支，级联与原位展开不会相互继承', (tester) async {
    final key = GlobalKey();
    Menu menu() => .new(
      key: key,
      style: const MenuStyle(style: Style(width: 160), itemStyle: Style(height: 42)),
      items: const [
        MenuItem(
          title: '更多',
          children: [MenuItem(title: '预览')],
        ),
      ],
    );
    final panels = find.byType(Menu);
    for (final desktop in [true, false, true]) {
      Components.instance = _Menus(desktop);
      await tester.pumpWidget(host(menu()));
      await tester.pumpAndSettle();
      expect(panels, findsOneWidget);
      final root = tester.getRect(panels);
      await tester.tap(label('更多'));
      await tester.pumpAndSettle();
      expect(panels, findsNWidgets(2));
      expect(tester.getRect(panels.last).left, desktop ? root.right : root.left);
      expect(
        find.byWidgetPredicate((w) => w is Div && w.style?.height == 1 && w.style?.width == '100%'),
        desktop ? findsNothing : findsOneWidget,
      );
      expect(label('更多'), findsOneWidget);
    }
  });

  testWidgets('子菜单按分支覆盖样式，以自身内边距对齐首行，不影响同级菜单', (tester) async {
    const style = MenuStyle(
      style: Style(width: 248, fontSize: 13, padding: EdgeInsets.all(5)),
      itemStyle: Style(height: 26, alignment: Alignment.centerLeft),
      leadingGap: 10,
      submenuOffset: Offset(4, 0),
    );
    await tester.pumpWidget(
      host(
        const Menu(
          style: style,
          items: [
            MenuItem(
              title: '打开方式',
              submenuStyle: MenuStyle(
                style: Style(width: 180, fontSize: 12, padding: EdgeInsets.all(8)),
                leadingPolicy: .none,
              ),
              children: [
                MenuItem(title: '预览', leading: SizedBox.square(dimension: 16)),
                MenuItem(title: '其他'),
              ],
            ),
            MenuItem(
              title: '共享',
              children: [MenuItem(title: '邮件')],
            ),
          ],
        ),
      ),
    );
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    final panels = find.byType(Menu);
    final root = tester.getRect(panels.first);
    final sub = tester.getRect(panels.last);
    expect(root.width, 248);
    expect(sub.size, const Size(180, 68));
    expect(sub.left - root.right, 4);
    expect(sub.top + 8, root.top + 5);
    expect(tester.getTopLeft(label('其他')).dx, sub.left + 8);
    expect(tester.getTopLeft(label('预览')).dx, sub.left + 8 + 16 + 10);
    expect(tester.widget<Menu>(panels.last).style.style?.fontSize, 12);

    await tester.tap(label('共享'));
    await tester.pumpAndSettle();
    expect(label('邮件'), findsOneWidget);
    expect(tester.getSize(panels.last).width, 248);
    expect(tester.widget<Menu>(panels.last).style, style);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('面板显式宽度撑满内容区，切换回 auto 或仅设上下限时按内容定宽', (tester) async {
    Future<void> check(Style style, double width) async {
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 400,
            child: Center(
              child: Menu(
                style: MenuStyle(style: style.copyWith(padding: const EdgeInsets.all(5))),
                items: const [
                  MenuItem(title: SizedBox(width: 60, height: 16)),
                  MenuItem.divider(),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(Menu)).width, width);
      expect(tester.getSize(find.byType(Scroll)).width, width - 10);
    }

    await check(const Style(width: 248), 248);
    await check(const Style(maxWidth: 248), 70);
    await check(const Style(width: '50%'), 200);
    await check(const Style(width: 'auto'), 70);
    await check(const Style(minWidth: 120), 120);
    await check(const Style(maxWidth: 50), 50);
  });

  testWidgets('最小宽度不截断被父级拉伸的菜单行、分隔线和边缘点击区', (tester) async {
    for (final desktop in [true, false]) {
      Components.instance = _Menus(desktop);
      var taps = 0;
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 328,
            child: Menu(
              style: const .new(
                style: .new(minWidth: 224, padding: .symmetric(horizontal: 8)),
                itemStyle: .new(minHeight: 48),
              ),
              items: [
                MenuItem(title: '打开', onPressed: () => taps++),
                const MenuItem.divider(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byType(Menu));
      final line = find.byWidgetPredicate((w) => w is Div && w.style?.height == 1 && w.style?.width == '100%');
      expect(tester.getSize(find.byType(Scroll)).width, 312);
      expect(tester.getSize(line).width, 312);
      for (final x in [panel.left + 9, panel.right - 9]) {
        await tester.tapAt(Offset(x, panel.top + 24));
        await tester.pumpAndSettle();
      }
      expect(taps, 2);
    }
  });

  testWidgets('hidden 不构建有内容的列，也不为间距和最小快捷键宽度留白', (tester) async {
    final title = SizedBox(width: 60, height: 16);
    final leading = SizedBox.square(dimension: 16);
    final trailing = SizedBox.square(dimension: 16);
    await tester.pumpWidget(
      host(
        Menu(
          style: MenuStyle(
            leadingPolicy: .hidden,
            trailingPolicy: .hidden,
            shortcutPolicy: .hidden,
            leadingGap: 10,
            minShortcutWidth: 100,
          ),
          items: [MenuItem(title: title, leading: leading, trailing: trailing, shortcut: Shortcut.copy)],
        ),
      ),
    );
    expect(find.byWidget(leading), findsNothing);
    expect(find.byWidget(trailing), findsNothing);
    expect(tester.getSize(find.byType(Menu)).width, 60);
  });

  testWidgets('按行显示快捷键时，独立标题和分组不叠加别行的快捷键宽度', (tester) async {
    const wide = SizedBox(width: 180, height: 20);
    const compact = SizedBox(width: 40, height: 20);
    for (final desktop in [true, false]) {
      Components.instance = _Menus(desktop);
      for (final policy in const <MenuSlotPolicy>[.none, .auto, .none]) {
        await tester.pumpWidget(
          host(
            Menu(
              style: MenuStyle(shortcutPolicy: policy, minShortcutWidth: 100),
              items: const [
                MenuItem.group(title: SizedBox(width: 190, height: 20)),
                MenuItem(title: wide),
                MenuItem(title: compact, shortcut: Shortcut.copy),
              ],
            ),
          ),
        );
        final width = policy == .none ? 190.0 : 280.0;
        expect(tester.getSize(find.byType(Menu)).width, width);
        expect(tester.getSize(find.byWidget(compact)).width, width - 100);
      }
    }
  });

  testWidgets('定宽菜单跳过标题固有宽度测量，窄面板仍为标题保留 24', (tester) async {
    // LayoutBuilder 不支持固有尺寸查询，定宽菜单应直接以快捷键列之外的剩余宽度布局它。
    final title = LayoutBuilder(builder: (_, _) => const SizedBox(height: 16));
    await tester.pumpWidget(
      host(
        Menu(
          style: const MenuStyle(
            style: Style(width: 120, padding: EdgeInsets.all(5)),
            itemStyle: Style(padding: EdgeInsets.symmetric(horizontal: 10)),
            minShortcutWidth: 100,
          ),
          items: [MenuItem(title: title, shortcut: Shortcut.copy, trailing: '›')],
        ),
      ),
    );
    expect(tester.getSize(find.byWidget(title)).width, 24);
    final shortcut = find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label);
    expect(tester.getSize(shortcut).width, 50);
  });

  testWidgets('独立菜单能展开子菜单，选择后只收起子菜单', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        Menu(
          items: [
            MenuItem(
              title: '文件',
              children: [MenuItem(title: '打开', onPressed: () => calls++)],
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
    await tester.pumpWidget(host(Menu(items: [])));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('锚点弹窗中的子项先执行命令再请求关闭，点击子面板属于内部操作', (tester) async {
    final popup = GlobalKey<PopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      host(
        Popup(
          key: popup,
          placement: .bottomStart,
          dismissOn: {.outsidePress},
          builder: (context) => Menu(
            onClose: () {
              events.add('请求关闭');
              Popup.of(context).close();
            },
            items: [
              MenuItem(
                title: '文件',
                children: [MenuItem(title: '打开', onPressed: () => events.add('命令'))],
              ),
            ],
          ),
          child: Div(style: Style(width: 80, height: 30)),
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
    expect(events, ['命令', '请求关闭']);
    expect(find.byType(Menu), findsNothing);
  });

  testWidgets('左右键优先处理子菜单，未处理的方向交还外层，Esc 只请求关闭一次', (tester) async {
    const ring = Color(0xff357aff);
    final keys = <LogicalKeyboardKey>[];
    var closed = 0;
    await tester.pumpWidget(
      host(
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) keys.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: Menu(
            onClose: () => closed++,
            items: [
              MenuItem(
                title: '文件',
                children: [
                  MenuItem(
                    title: '打开',
                    style: const Style(onFocusVisible: Style(bgColor: ring)),
                  ),
                ],
              ),
              MenuItem(title: '编辑'),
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
    final focused = FocusManager.instance.primaryFocus!.context!.findRenderObject()! as RenderDiv;
    expect(focused.committedResolvedStyle.box.bgColor, ring);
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
