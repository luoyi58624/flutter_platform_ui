import 'package:core_widgets/cores.dart' as core show Div, FloatingToolbar, Menu, SelectionArea, Text;
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  final windows = TargetPlatformVariant.only(.windows);
  final menu = find.byType(Menu);
  const text = 'hello world';
  const selection = TextSelection(baseOffset: 0, extentOffset: 5);

  testWidgets('编辑器选区采用 Win10 系统高亮底色，显式选择色仍可覆盖', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(800, 500);
    addTearDown(t.view.reset);
    final key = GlobalKey<InputState>();
    final boundary = GlobalKey();
    Future<void> check(Style? style, int expected) async {
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: boundary,
            child: core.Div(
              style: style,
              child: Input(key: key, autofocus: true, value: '     world'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      key.currentState!.setSelection(selection);
      await t.pumpAndSettle();
      final pixels = await Pixels.read(t, boundary);
      pixels.check(20, 10, expected);
    }

    await check(null, 0x0078d7);
    await check(const .new(onSelection: .new(bgColor: .new(0xffcc2299))), 0xcc2299);
  });

  Future<void> rightClick(WidgetTester t, Finder anchor) async {
    await t.tapAt(t.getTopLeft(anchor) + const Offset(21, 10), kind: .mouse, buttons: kSecondaryMouseButton);
    await t.pumpAndSettle();
  }

  for (final document in [false, true]) {
    testWidgets('${document ? "文档" : "文本框"}的右键进入同一套 Win32 菜单；Esc 保留焦点、选区，过期剪切不生效', (t) async {
      final key = GlobalKey<InputState>();
      final field = document
          ? SizedBox(
              height: 120,
              child: WinTextEditor(key: key, autofocus: true, value: text),
            )
          : Input(key: key, autofocus: true, value: text);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(800, 500);
      addTearDown(t.view.reset);
      await t.pumpWidget(WinStage.build(field, dark: document));
      await t.pumpAndSettle();
      final state = key.currentState!;
      state.setSelection(selection);
      await t.pumpAndSettle();
      await rightClick(t, find.byKey(key));
      expect(find.byType(core.Menu), findsOneWidget);
      expect(menu, findsOneWidget);
      final entries = t.widget<Menu>(menu).items;
      expect(entries.map((i) => i.title), ['Cut', 'Copy', 'Paste', null, 'Select all']);
      expect(entries[3].isDivider, isTrue);
      expect(entries.first.disabled, isFalse);
      expect(entries.first.shortcut, isNotNull);
      final labels = t.widgetList<core.Text>(find.descendant(of: menu, matching: find.byType(core.Text)));
      expect(labels.map((w) => w.data), ['Cut', 'Copy', 'Paste', 'Select all']);
      expect(t.getSize(menu).height, 6 + 22 * 4 + 7);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(state.focused, isTrue);
      expect(state.selection, selection);
      await rightClick(t, find.byKey(key));
      entries.first.onPressed!();
      await t.pumpAndSettle();
      expect(state.text, text);
      expect(menu, findsOneWidget);
      if (document) {
        // 右侧没有显示快捷键列时，菜单仍应将组合键交给原选区命令。
        await t.sendKeyDownEvent(.controlLeft);
        await t.sendKeyEvent(.keyA);
        await t.sendKeyUpEvent(.controlLeft);
      } else {
        await t.tapAt(t.getRect(menu).bottomCenter - const Offset(0, 14));
      }
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(state.selection.start, 0);
      expect(state.selection.end, text.length);
      expect(state.focused, isTrue);
    }, variant: windows);
  }

  testWidgets('只读文字块不提供剪切或粘贴；关闭内置菜单时不抢占外层右键', (t) async {
    final selection = SelectionController();
    addTearDown(selection.dispose);
    Future<void> build(bool enabled) async {
      await t.pumpWidget(
        WinStage.build(core.SelectionArea(controller: selection, contextMenuEnabled: enabled, child: core.Text(text))),
      );
      await t.pumpAndSettle();
      selection.selectAll();
      await t.pump();
      await rightClick(t, find.byType(core.SelectionArea));
    }

    await build(true);
    final items = t.widget<Menu>(menu).items;
    expect(items.map((i) => i.title), ['Copy', null, 'Select all']);
    expect(items.first.disabled, isFalse);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(selection.text, text);
    await build(false);
    expect(find.byType(core.Menu), findsNothing);
  }, variant: windows);

  testWidgets('触摸长按保留选区工具栏，不打开鼠标菜单', (t) async {
    await t.pumpWidget(WinStage.build(const Input(value: text)));
    await t.pumpAndSettle();
    await t.longPressAt(t.getTopLeft(find.byType(Input)) + const Offset(21, 10));
    await t.pumpAndSettle();
    expect(find.byType(core.FloatingToolbar), findsOneWidget);
    expect(menu, findsNothing);
  });
}
