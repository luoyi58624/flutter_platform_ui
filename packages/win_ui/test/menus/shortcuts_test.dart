import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  const file = '文件(F)';
  const edit = '编辑(E)';
  Widget window(GlobalKey<MenuBarState> bar, Widget child, {bool aero = false}) {
    Components.instance = WinComponents(win7: aero);
    return App(
      child: WidgetsApp(
        color: const Color(0xffffffff),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (_, navigator) => navigator!,
        home: Column(
          children: [
            WinMenuBar(
              key: bar,
              items: const [
                MenuItem(
                  title: file,
                  children: [MenuItem(title: '新建')],
                ),
                MenuItem(
                  title: edit,
                  children: [MenuItem(title: '复制')],
                ),
              ],
            ),
            const Spacer(),
            child,
          ],
        ),
      ),
    );
  }

  Future<void> send(WidgetTester t, LogicalKeyboardKey key, {LogicalKeyboardKey? modifier}) async {
    if (modifier != null) await t.sendKeyDownEvent(modifier);
    await t.sendKeyEvent(key);
    if (modifier != null) await t.sendKeyUpEvent(modifier);
    await t.pumpAndSettle();
  }

  testWidgets('命令浮层 Home、End 跳过标题、禁用行和分隔线，回车激活对应命令', (t) async {
    final bar = GlobalKey<MenuBarState>();
    final popup = GlobalKey<PopupState>();
    final selected = <int>[];
    await t.pumpWidget(
      window(
        bar,
        WinContextMenu(
          popupKey: popup,
          items: [
            const MenuItem.group(title: '分组'),
            const MenuItem(title: '不可用', disabled: true),
            MenuItem(title: '还原', onPressed: () => selected.add(1)),
            const MenuItem.divider(),
            MenuItem(title: '属性', onPressed: () => selected.add(2)),
            const MenuItem(title: '不可用', disabled: true),
          ],
          child: const Text('文件'),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final key in [LogicalKeyboardKey.home, LogicalKeyboardKey.end]) {
      popup.currentState!.open(position: const Offset(40, 55));
      await t.pumpAndSettle();
      await send(t, key);
      await send(t, LogicalKeyboardKey.enter);
      expect(popup.currentState!.isOpen, isFalse);
    }
    expect(selected, [1, 2]);
  }, variant: windows);

  for (final native in [false, true]) {
    testWidgets('${native ? 'EditableText' : 'WinInput'} 组字不让出 Alt/F10、菜单键与组合键，提交后可反复接管', (t) async {
      final bar = GlobalKey<MenuBarState>();
      final popup = GlobalKey<PopupState>();
      final input = GlobalKey<InputState>();
      final focus = FocusNode();
      final controller = TextEditingController();
      addTearDown(focus.dispose);
      addTearDown(controller.dispose);
      await t.pumpWidget(
        window(
          bar,
          WinContextMenu(
            popupKey: popup,
            items: const [MenuItem(title: '粘贴')],
            child: native
                ? EditableText(
                    controller: controller,
                    focusNode: focus,
                    style: const TextStyle(fontSize: 14),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xff888888),
                  )
                : WinInput(key: input, focusNode: focus),
          ),
        ),
      );
      focus.requestFocus();
      await t.pumpAndSettle();
      const draft = TextEditingValue(
        text: '项目jihua',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 2, end: 7),
      );
      t.testTextInput.updateEditingValue(draft);
      await t.pumpAndSettle();
      for (final (key, modifier) in [
        (LogicalKeyboardKey.f10, null),
        (LogicalKeyboardKey.altLeft, null),
        (LogicalKeyboardKey.keyF, LogicalKeyboardKey.altLeft),
        (LogicalKeyboardKey.f10, LogicalKeyboardKey.shiftLeft),
        (LogicalKeyboardKey.contextMenu, null),
      ]) {
        await send(t, key, modifier: modifier);
        expect(focus.hasPrimaryFocus, isTrue, reason: '$modifier + $key');
        expect(bar.currentState!.openedKey, isNull);
        expect(popup.currentState!.isOpen, isFalse);
        expect(t.testTextInput.hasAnyClients, isTrue);
        expect(native ? controller.value : input.currentState!.editingValue.value, draft);
      }
      // 候选在 Alt 抬起前确认，不得误认为单击 Alt。
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      t.testTextInput.enterText('项目计划');
      await t.pumpAndSettle();
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await t.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(native ? controller.text : input.currentState!.text, '项目计划');
      await send(t, LogicalKeyboardKey.f10, modifier: LogicalKeyboardKey.shiftLeft);
      expect(popup.currentState!.isOpen, isTrue);
      await send(t, LogicalKeyboardKey.escape);
      expect(focus.hasPrimaryFocus, isTrue);
      await send(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      expect(bar.currentState!.openedKey, file);
      await send(t, LogicalKeyboardKey.escape);
      await send(t, LogicalKeyboardKey.escape);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(t.testTextInput.hasAnyClients, isTrue);
      expect(t.takeException(), isNull);
    }, variant: windows);
  }

  for (final aero in [true, false]) {
    testWidgets('Win${aero ? 7 : 10} 键盘展开后鼠标点到另一行，再从菜单退出时只归还本轮焦点', (t) async {
      final bar = GlobalKey<MenuBarState>();
      final search = FocusNode();
      final popup = GlobalKey<PopupState>();
      addTearDown(search.dispose);
      const row = Key('document');
      await t.pumpWidget(
        window(
          bar,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WinInput(focusNode: search, autofocus: true),
              WinContextMenu(
                popupKey: popup,
                items: const [MenuItem(title: '属性')],
                child: WinListItem(key: row, title: '会议记录.docx', onTap: (_) {}),
              ),
            ],
          ),
          aero: aero,
        ),
      );
      await t.pumpAndSettle();
      expect(search.hasPrimaryFocus, isTrue);
      await send(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      expect(bar.currentState!.openedKey, file);
      await t.tap(find.byKey(row), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(bar.currentState!.openedKey, isNull);
      final document = FocusManager.instance.primaryFocus!;
      expect(document.context!.findAncestorWidgetOfExactType<WinListItem>()?.key, row);
      for (final fromPopup in [false, true]) {
        if (fromPopup) {
          await send(t, LogicalKeyboardKey.contextMenu);
          expect(popup.currentState!.isOpen, isTrue);
        }
        await t.tap(find.byKey(const ValueKey<Object>(file)).first, kind: PointerDeviceKind.mouse);
        await t.pumpAndSettle();
        expect(popup.currentState!.isOpen, isFalse);
        expect(bar.currentState!.openedKey, file);
        await send(t, LogicalKeyboardKey.arrowRight);
        expect(bar.currentState!.openedKey, edit);
        await send(t, LogicalKeyboardKey.escape);
        await send(t, LogicalKeyboardKey.escape);
        expect(document.hasPrimaryFocus, isTrue, reason: 'fromPopup=$fromPopup');
        expect(search.hasPrimaryFocus, isFalse);
        expect(t.testTextInput.hasAnyClients, isFalse);
      }
      await send(t, LogicalKeyboardKey.f10);
      await send(t, LogicalKeyboardKey.f10);
      expect(document.hasPrimaryFocus, isTrue);
    }, variant: windows);
  }
}
