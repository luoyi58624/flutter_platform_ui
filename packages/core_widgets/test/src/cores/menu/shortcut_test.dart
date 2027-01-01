import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _Mnemonics extends Components {
  @override
  MenuState createMenuState() => _MnemonicMenu();
}

class _MnemonicMenu extends MenuState {
  @override
  String? Function(MenuItem) get accessKey =>
      (item) => (item.title as String)[0];
}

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

  testWidgets('像素对齐的快捷键按物理像素向上取整，跨屏后重新测量，普通菜单沿用逻辑像素', (tester) async {
    addTearDown(tester.view.reset);
    final key = find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label);
    for (final snap in [true, false]) {
      await tester.pumpWidget(
        host(
          Menu(
            style: .new(
              style: .new(options: .new(pixelSnap: snap)),
              shortcutGap: .37,
            ),
            items: const [.new(title: '复制', shortcut: .copy)],
          ),
        ),
      );
      for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
        tester.view.devicePixelRatio = ratio;
        tester.view.physicalSize = const Size(640, 480) * ratio;
        await tester.pumpAndSettle();
        final cell = tester.renderObject<RenderDiv>(key);
        final width = cell.getMaxIntrinsicWidth(double.infinity);
        final scale = snap ? ratio : 1.0;
        expect(cell.size.width, closeTo((width * scale).ceil() / scale, .001));
      }
    }
  }, variant: TargetPlatformVariant.only(.windows));

  for (final desktop in [true, false]) {
    testWidgets('助记键只在持焦层生效，分支使用同一激活入口，禁用项占位，显式快捷键优先 desktop=$desktop', (tester) async {
      final previous = Components.instance;
      addTearDown(() => Components.instance = previous);
      Components.instance = _Mnemonics();
      final events = <String>[];
      await tester.pumpWidget(
        host(
          Menu(
            onClose: () => events.add('关闭'),
            items: [
              const MenuItem.group(title: 'A 不可选'),
              const MenuItem.divider(),
              MenuItem(
                title: 'A 分支',
                children: [
                  MenuItem(title: 'T 可用', onPressed: () => events.add('子菜单')),
                  MenuItem(title: 'D 禁用', disabled: true, onPressed: () => events.add('不可用')),
                  MenuItem(title: 'd 重复', onPressed: () => events.add('不可越过禁用项')),
                ],
              ),
              MenuItem(title: 'Z 父层', onPressed: () => events.add('父菜单')),
              MenuItem(title: 't 父层同名', onPressed: () => events.add('同名')),
              MenuItem(title: 'B 冲突', onPressed: () => events.add('冲突')),
              MenuItem(title: 'S 显式快捷键', shortcut: const Shortcut(.keyB), onPressed: () => events.add('快捷键')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await chord(tester, .controlLeft, .keyZ);
      await tester.sendKeyEvent(.keyB);
      await tester.pumpAndSettle();
      expect(events, ['快捷键', '关闭']);
      events.clear();
      await tester.sendKeyEvent(.keyA);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(.keyD);
      await tester.sendKeyEvent(.keyZ);
      expect(events, isEmpty);
      await tester.sendKeyDownEvent(.keyT);
      await tester.sendKeyRepeatEvent(.keyT);
      await tester.sendKeyUpEvent(.keyT);
      await tester.pumpAndSettle();
      expect(events, ['子菜单', '关闭']);
    }, variant: TargetPlatformVariant.only(desktop ? .windows : .android));
  }

  testWidgets('快捷键只弱化深色行文字，焦点移动时跟随高亮标题色', (tester) async {
    await tester.pumpWidget(
      host(
        Menu(
          style: PlatformMenuStyle.desktop,
          items: [
            MenuItem(title: '拷贝', shortcut: Shortcut.copy),
            MenuItem(title: '粘贴', shortcut: Shortcut.paste),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final muted = PlatformMenuStyle.desktop.style!.color!.withValues(alpha: .54);
    expect(shortcutStyle(tester, Shortcut.copy).textStyle.color, muted);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    final focused = shortcutStyle(tester, Shortcut.copy);
    expect(focused.textStyle.color, Color(0xffffffff));
    expect(focused.box.opacity ?? 1, 1);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(shortcutStyle(tester, Shortcut.copy).textStyle.color, muted);
    expect(shortcutStyle(tester, Shortcut.paste).textStyle.color, Color(0xffffffff));
  });

  testWidgets('快捷键按实际文字明暗取色，保留原有透明度和自定义样式', (tester) async {
    Future<ResolvedStyle> pump(Color color, {Style? shortcut}) async {
      await tester.pumpWidget(
        host(
          Menu(
            style: PlatformMenuStyle.desktop.merge(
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
    expect((await pump(dark)).textStyle.color, dark.withValues(alpha: dark.a * .54));
    expect((await pump(light)).textStyle.color, light);
    final custom = await pump(dark, shortcut: Style(color: Color(0xff334455)));
    expect(custom.textStyle.color, Color(0xff334455));
    expect(custom.box.opacity ?? 1, 1);
    final translucent = await pump(dark, shortcut: Style(opacity: .8));
    expect(translucent.textStyle.color, dark);
    expect(translucent.box.opacity, .8);
  });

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
    expect(events, ['打开', '复制', '关闭']);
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
    expect(events, ['外层保存', '另存为', '关闭']);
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
