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

  testWidgets('方向、空格和删除类键使用符号，修饰键沿用当前平台的写法', (tester) async {
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    expect(ElShortcut(.backspace, primary: true).label, apple ? '⌘⌫' : 'Ctrl+⌫');
    expect(ElShortcut(.delete).label, '⌦');
    expect(ElShortcut(.space).label, '␣');
    expect(ElShortcut(.space, control: true).label, apple ? '⌃␣' : 'Ctrl+␣');
    expect(ElShortcut.copy.label, apple ? '⌘C' : 'Ctrl+C');
    expect(ElShortcut.paste.label, apple ? '⌘V' : 'Ctrl+V');
    expect(ElShortcut(.arrowLeft, control: true, alt: true).label, apple ? '⌃⌥←' : 'Ctrl+Alt+←');
    expect(ElShortcut(.arrowRight, control: true, alt: true).label, apple ? '⌃⌥→' : 'Ctrl+Alt+→');
    expect(ElShortcut(.arrowUp).label, '↑');
    expect(ElShortcut(.arrowDown).label, '↓');
  }, variant: TargetPlatformVariant.all());

  testWidgets('非 Apple 平台其余特殊键保留键帽名称或常用缩写', (tester) async {
    expect(ElShortcut(.enter).label, 'Enter');
    expect(ElShortcut(.numpadEnter).label, 'Num Enter');
    expect(ElShortcut(.escape).label, 'Esc');
    expect(ElShortcut(.tab).label, 'Tab');
    expect(ElShortcut(.home).label, 'Home');
    expect(ElShortcut(.end).label, 'End');
    expect(ElShortcut(.pageUp).label, 'PgUp');
    expect(ElShortcut(.pageDown).label, 'PgDn');
    expect(ElShortcut(.insert).label, 'Ins');
    expect(ElShortcut(.clear).label, 'Clear');
    expect(ElShortcut(.capsLock).label, 'Caps Lock');
    expect(ElShortcut(.numLock).label, 'Num Lock');
    expect(ElShortcut(.scrollLock).label, 'ScrLk');
    expect(ElShortcut(.printScreen).label, 'PrtSc');
    expect(ElShortcut(.pause).label, 'Pause');
    expect(ElShortcut(.contextMenu).label, 'Menu');
    expect(ElShortcut(.f12).label, 'F12');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux}));

  testWidgets('Apple 菜单使用键盘符号，按 Control、Option、Shift、Command 排列修饰键', (tester) async {
    expect(ElShortcut(.keyA, control: true, alt: true, shift: true, meta: true).label, '⌃⌥⇧⌘A');
    expect(ElShortcut(.enter, primary: true).label, '⌘↩');
    expect(ElShortcut(.numpadEnter).label, '⌤');
    expect(ElShortcut(.escape).label, '⎋');
    expect(ElShortcut(.tab).label, '⇥');
    expect(ElShortcut(.home).label, '↖');
    expect(ElShortcut(.end).label, '↘');
    expect(ElShortcut(.pageUp).label, '⇞');
    expect(ElShortcut(.pageDown).label, '⇟');
    expect(ElShortcut(.clear).label, '⌧');
    expect(ElShortcut(.capsLock).label, '⇪');
    expect(ElShortcut(.printScreen).label, 'PrtSc');
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.iOS}));

  testWidgets('平台提示与实际命令键一致，右键菜单只在打开时执行一次', (tester) async {
    final apple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    final modifier = apple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    final other = apple ? LogicalKeyboardKey.controlLeft : LogicalKeyboardKey.metaLeft;
    const saveAs = ElShortcut(LogicalKeyboardKey.keyS, primary: true, shift: true);
    expect(saveAs.label, apple ? '⇧⌘S' : 'Ctrl+Shift+S');
    expect(ElShortcut.undo.label, apple ? '⌘Z' : 'Ctrl+Z');
    expect(ElShortcut.redo.label, apple ? '⇧⌘Z' : 'Ctrl+Y');
    final popup = GlobalKey<ElPopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      host(
        ElContextMenu(
          popupKey: popup,
          menus: [
            ElMenuItem(title: '复制', shortcut: ElShortcut.copy, onPressed: () => events.add('复制')),
            ElMenuItem(title: '剪切', shortcut: ElShortcut.cut, disabled: true, onPressed: () => events.add('剪切')),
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
    expect(find.byType(ElMenu), findsNothing);
    expect(events, ['打开', '关闭', '复制']);
    await chord(tester, modifier, LogicalKeyboardKey.keyC);
    expect(events, hasLength(3));
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.iOS}));

  testWidgets('持焦面板精确匹配修饰键，长按不重复，未匹配的按键交给外层', (tester) async {
    final events = <String>[];
    const saveAs = ElShortcut(LogicalKeyboardKey.keyS, primary: true, shift: true);
    await tester.pumpWidget(
      host(
        CallbackShortcuts(
          bindings: {ElShortcut.save: () => events.add('外层保存'), ElShortcut.cut: () => events.add('外层剪切')},
          child: ElMenu(
            onClose: () => events.add('关闭'),
            items: [
              ElMenuItem(title: '另存为', shortcut: saveAs, onPressed: () => events.add('另存为')),
              const ElMenuItem(title: '剪切', shortcut: ElShortcut.cut, disabled: true),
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
        ElMenu(
          items: [
            const ElMenuItem(
              title: '文件',
              children: [ElMenuItem(title: '打开')],
            ),
            ElMenuItem(
              title: '提交',
              shortcut: const ElShortcut(LogicalKeyboardKey.enter, control: true),
              onPressed: () => events.add('提交'),
            ),
            ElMenuItem(
              title: '下一页',
              shortcut: const ElShortcut(LogicalKeyboardKey.arrowRight, control: true),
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
    expect(find.byType(ElMenu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(ElMenu), findsNWidgets(2));
  });

  testWidgets('持焦的子菜单快捷键优先，未命中时可执行父菜单命令', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      host(
        ElMenu(
          items: [
            ElMenuItem(
              title: '文件',
              children: [ElMenuItem(title: '另存', shortcut: ElShortcut.save, onPressed: () => events.add('子层'))],
            ),
            ElMenuItem(title: '保存', shortcut: ElShortcut.save, onPressed: () => events.add('父层')),
            ElMenuItem(title: '复制', shortcut: ElShortcut.copy, onPressed: () => events.add('复制')),
            const ElMenuItem(title: '粘贴', shortcut: ElShortcut.paste),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> open() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.byType(ElMenu), findsNWidgets(2));
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyS);
    expect(events, ['子层']);
    expect(find.byType(ElMenu), findsOneWidget);
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyC);
    expect(events, ['子层', '复制']);
    expect(find.byType(ElMenu), findsOneWidget);
    await open();
    await chord(tester, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyV);
    expect(events, ['子层', '复制']);
    expect(find.byType(ElMenu), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
