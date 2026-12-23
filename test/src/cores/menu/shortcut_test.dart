import 'package:base_ui/base_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => Overlay.wrap(child: Center(child: child)),
  );

  Future<void> chord(WidgetTester tester, LogicalKeyboardKey modifier, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
  }

  ResolvedStyle shortcutStyle(WidgetTester tester, Shortcut shortcut) {
    final label = find.byWidgetPredicate((w) => w is Div && w.child == shortcut.label);
    return tester.renderObject<RenderDiv>(label).committedResolvedStyle;
  }

  testWidgets('快捷键只弱化深色行文字，焦点移动时跟随高亮标题色', (tester) async {
    await tester.pumpWidget(
      host(
        Menu(
          style: MenuStyle.defaultDesktopStyle,
          items: [
            MenuItem(title: '拷贝', shortcut: Shortcut.copy),
            MenuItem(title: '粘贴', shortcut: Shortcut.paste),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final muted = MenuStyle.defaultDesktopStyle.style!.color!.withValues(alpha: .54);
    expect(shortcutStyle(tester, Shortcut.copy).inheritedText.color, muted);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    final focused = shortcutStyle(tester, Shortcut.copy);
    expect(focused.inheritedText.color, Color(0xffffffff));
    expect(focused.box.opacity ?? 1, 1);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(shortcutStyle(tester, Shortcut.copy).inheritedText.color, muted);
    expect(shortcutStyle(tester, Shortcut.paste).inheritedText.color, Color(0xffffffff));
  });

  testWidgets('快捷键按实际文字明暗取色，保留原有透明度和自定义样式', (tester) async {
    Future<ResolvedStyle> pump(Color color, {Style? shortcut}) async {
      await tester.pumpWidget(
        host(
          Menu(
            style: MenuStyle.defaultDesktopStyle.merge(
              MenuStyle(
                style: Style(color: color),
                shortcutStyle: shortcut,
              ),
            ),
            items: [MenuItem(title: '拷贝', shortcut: Shortcut.copy)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      return shortcutStyle(tester, Shortcut.copy);
    }

    final dark = Color(0x80ababab);
    final light = Color(0x80acacac);
    expect((await pump(dark)).inheritedText.color, dark.withValues(alpha: dark.a * .54));
    expect((await pump(light)).inheritedText.color, light);
    final custom = await pump(dark, shortcut: Style(color: Color(0xff334455)));
    expect(custom.inheritedText.color, Color(0xff334455));
    expect(custom.box.opacity ?? 1, 1);
    final translucent = await pump(dark, shortcut: Style(opacity: .8));
    expect(translucent.inheritedText.color, dark);
    expect(translucent.box.opacity, .8);
  });

  testWidgets('方向、空格和删除类键使用符号，修饰键沿用当前平台的写法', (tester) async {
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    expect(Shortcut(.backspace, primary: true).label, apple ? '⌘⌫' : 'Ctrl+⌫');
    expect(Shortcut(.delete).label, '⌦');
    expect(Shortcut(.space).label, '␣');
    expect(Shortcut(.space, control: true).label, apple ? '⌃␣' : 'Ctrl+␣');
    expect(Shortcut.copy.label, apple ? '⌘C' : 'Ctrl+C');
    expect(Shortcut.paste.label, apple ? '⌘V' : 'Ctrl+V');
    expect(Shortcut(.arrowLeft, control: true, alt: true).label, apple ? '⌃⌥←' : 'Ctrl+Alt+←');
    expect(Shortcut(.arrowRight, control: true, alt: true).label, apple ? '⌃⌥→' : 'Ctrl+Alt+→');
    expect(Shortcut(.arrowUp).label, '↑');
    expect(Shortcut(.arrowDown).label, '↓');
  }, variant: TargetPlatformVariant.all());

  testWidgets('非 Apple 平台其余特殊键保留键帽名称或常用缩写', (tester) async {
    expect(Shortcut(.enter).label, 'Enter');
    expect(Shortcut(.numpadEnter).label, 'Num Enter');
    expect(Shortcut(.escape).label, 'Esc');
    expect(Shortcut(.tab).label, 'Tab');
    expect(Shortcut(.home).label, 'Home');
    expect(Shortcut(.end).label, 'End');
    expect(Shortcut(.pageUp).label, 'PgUp');
    expect(Shortcut(.pageDown).label, 'PgDn');
    expect(Shortcut(.insert).label, 'Ins');
    expect(Shortcut(.clear).label, 'Clear');
    expect(Shortcut(.capsLock).label, 'Caps Lock');
    expect(Shortcut(.numLock).label, 'Num Lock');
    expect(Shortcut(.scrollLock).label, 'ScrLk');
    expect(Shortcut(.printScreen).label, 'PrtSc');
    expect(Shortcut(.pause).label, 'Pause');
    expect(Shortcut(.contextMenu).label, 'Menu');
    expect(Shortcut(.f12).label, 'F12');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux}));

  testWidgets('Apple 菜单使用键盘符号，按 Control、Option、Shift、Command 排列修饰键', (tester) async {
    expect(Shortcut(.keyA, control: true, alt: true, shift: true, meta: true).label, '⌃⌥⇧⌘A');
    expect(Shortcut(.enter, primary: true).label, '⌘↩');
    expect(Shortcut(.numpadEnter).label, '⌤');
    expect(Shortcut(.escape).label, '⎋');
    expect(Shortcut(.tab).label, '⇥');
    expect(Shortcut(.home).label, '↖');
    expect(Shortcut(.end).label, '↘');
    expect(Shortcut(.pageUp).label, '⇞');
    expect(Shortcut(.pageDown).label, '⇟');
    expect(Shortcut(.clear).label, '⌧');
    expect(Shortcut(.capsLock).label, '⇪');
    expect(Shortcut(.printScreen).label, 'PrtSc');
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.iOS}));

  testWidgets('平台提示与实际命令键一致，右键菜单只在打开时执行一次', (tester) async {
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    final modifier = apple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    final other = apple ? LogicalKeyboardKey.controlLeft : LogicalKeyboardKey.metaLeft;
    const saveAs = Shortcut(LogicalKeyboardKey.keyS, primary: true, shift: true);
    expect(saveAs.label, apple ? '⇧⌘S' : 'Ctrl+Shift+S');
    expect(Shortcut.undo.label, apple ? '⌘Z' : 'Ctrl+Z');
    expect(Shortcut.redo.label, apple ? '⇧⌘Z' : 'Ctrl+Y');
    final popup = GlobalKey<PopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      host(
        ContextMenu(
          popupKey: popup,
          // iOS 默认隐藏按键提示，这里显式启用以同时验证符号和实际按键。
          style: const MenuStyle(shortcutPolicy: .auto),
          menus: [
            MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => events.add('复制')),
            MenuItem(title: '剪切', shortcut: Shortcut.cut, disabled: true, onPressed: () => events.add('剪切')),
          ],
          onOpenChanged: (open) => events.add(open ? '打开' : '关闭'),
          child: const SizedBox(width: 100, height: 100),
        ),
      ),
    );
    await chord(tester, modifier, LogicalKeyboardKey.keyC);
    expect(events, isEmpty);
    popup.currentState!.open(position: const Offset(100, 100));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.child == (apple ? '⌘C' : 'Ctrl+C')), findsOneWidget);
    await chord(tester, other, LogicalKeyboardKey.keyC);
    await chord(tester, modifier, LogicalKeyboardKey.keyX);
    expect(events, ['打开']);
    await chord(tester, modifier, LogicalKeyboardKey.keyC);
    expect(find.byType(Menu), findsNothing);
    expect(events, ['打开', '关闭', '复制']);
    await chord(tester, modifier, LogicalKeyboardKey.keyC);
    expect(events, hasLength(3));
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.iOS}));

  testWidgets('持焦面板精确匹配修饰键，长按不重复，未匹配的按键交给外层', (tester) async {
    final events = <String>[];
    const saveAs = Shortcut(LogicalKeyboardKey.keyS, primary: true, shift: true);
    await tester.pumpWidget(
      host(
        CallbackShortcuts(
          bindings: {Shortcut.save: () => events.add('外层保存'), Shortcut.cut: () => events.add('外层剪切')},
          child: Menu(
            onClose: () => events.add('关闭'),
            items: [
              MenuItem(title: '另存为', shortcut: saveAs, onPressed: () => events.add('另存为')),
              const MenuItem(title: '剪切', shortcut: Shortcut.cut, disabled: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftRight);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(events, ['外层保存', '关闭', '另存为']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('组合键先于焦点行的回车激活和向右展开，普通回车仍打开子菜单', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      host(
        Menu(
          items: [
            const MenuItem(
              title: '文件',
              children: [MenuItem(title: '打开')],
            ),
            MenuItem(
              title: '提交',
              shortcut: const Shortcut(LogicalKeyboardKey.enter, control: true),
              onPressed: () => events.add('提交'),
            ),
            MenuItem(
              title: '下一页',
              shortcut: const Shortcut(LogicalKeyboardKey.arrowRight, control: true),
              onPressed: () => events.add('下一页'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.enter);
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.arrowRight);
    expect(events, ['提交', '下一页']);
    expect(find.byType(Menu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
  });

  testWidgets('持焦的子菜单快捷键优先，未命中时可执行父菜单命令', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      host(
        Menu(
          items: [
            MenuItem(
              title: '文件',
              children: [MenuItem(title: '另存', shortcut: Shortcut.save, onPressed: () => events.add('子层'))],
            ),
            MenuItem(title: '保存', shortcut: Shortcut.save, onPressed: () => events.add('父层')),
            MenuItem(title: '复制', shortcut: Shortcut.copy, onPressed: () => events.add('复制')),
            const MenuItem(title: '粘贴', shortcut: Shortcut.paste),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> open() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.byType(Menu), findsNWidgets(2));
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyS);
    expect(events, ['子层']);
    expect(find.byType(Menu), findsOneWidget);
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyC);
    expect(events, ['子层', '复制']);
    expect(find.byType(Menu), findsOneWidget);
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyV);
    expect(events, ['子层', '复制']);
    expect(find.byType(Menu), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
