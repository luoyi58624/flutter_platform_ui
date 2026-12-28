import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/ui.dart';

import 'support/evidence.dart';
import 'support/projects.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  Finder at(String name) => find.byKey(Key(name));
  String label(WidgetTester t, String key) => t.widget<Text>(at(key)).data as String;
  Future<void> send(WidgetTester t, LogicalKeyboardKey key, {LogicalKeyboardKey? modifier}) async {
    if (modifier != null) await t.sendKeyDownEvent(modifier);
    await t.sendKeyEvent(key);
    if (modifier != null) await t.sendKeyUpEvent(modifier);
    await t.pumpAndSettle();
  }

  for (final aero in [true, false]) {
    final name = aero ? 'Win7' : 'Win10';
    testWidgets('$name 高倍率矮窗：三级菜单重排后原行仍可见，删除末项可在相邻文件继续操作', (t) async {
      final screen = await Evidence.mount(
        t,
        ProjectExample(win7: aero, dark: !aero),
        const .new(320, 348),
        scale: 1.85,
      );
      final file = at('项目计划书.docx');
      await t.tapAt(t.getTopLeft(file) + const Offset(70, 6), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(label(t, 'status'), '项目计划书.docx');
      final original = FocusManager.instance.primaryFocus!;
      await send(t, LogicalKeyboardKey.contextMenu);
      await send(t, LogicalKeyboardKey.arrowDown);
      await send(t, LogicalKeyboardKey.arrowRight);
      await send(t, LogicalKeyboardKey.arrowRight);
      await send(t, LogicalKeyboardKey.enter);
      // 按名称排序，原第 4 行移至倒数第二行，真实大字体下会越过矮窗口的预加载区域。
      expect(FocusManager.instance.primaryFocus, same(original));
      expect(file.hitTestable(), findsOneWidget);
      expect(t.getBottomLeft(file).dy, lessThanOrEqualTo(t.getTopLeft(at('count')).dy));
      expect(t.getTopLeft(file).dy, greaterThan(t.getTopLeft(at('需求清单.xlsx')).dy));
      expect(t.getTopLeft(file).dy, lessThan(t.getTopLeft(at('项目预算.xlsx')).dy));
      if (aero) await Evidence.save(t, screen, 'win7-sorted');
      await send(t, LogicalKeyboardKey.f10, modifier: LogicalKeyboardKey.shiftLeft);
      // Enter 经行激活事件分发，不能只测直接命中菜单快捷键的 Delete。
      for (var i = 0; i < 4; i++) {
        await send(t, LogicalKeyboardKey.arrowDown);
      }
      await send(t, LogicalKeyboardKey.enter);
      expect(t.takeException(), isNull);
      expect(label(t, 'status'), '已删除 项目计划书.docx');
      expect(label(t, 'count'), '11 个项目');
      expect(at('项目预算.xlsx').hitTestable(), findsOneWidget);
      await send(t, LogicalKeyboardKey.delete);
      expect(label(t, 'count'), '11 个项目', reason: '未打开菜单时不能误删另一行');
      await send(t, LogicalKeyboardKey.contextMenu);
      await send(t, LogicalKeyboardKey.delete);
      expect(label(t, 'status'), '已删除 项目预算.xlsx');
      expect(label(t, 'count'), '10 个项目');
      final selected = find.descendant(of: at('需求清单.xlsx'), matching: find.byType(WinListItem));
      expect(t.widget<WinListItem>(selected).selected, isTrue);
      if (!aero) await Evidence.save(t, screen, 'win10-previous');
      await send(t, LogicalKeyboardKey.contextMenu);
      expect(label(t, 'status'), '已删除 项目预算.xlsx', reason: '菜单键仍作用在当前行，未切到其他文件');
      await send(t, LogicalKeyboardKey.delete);
      expect(label(t, 'status'), '已删除 需求清单.xlsx');
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$name 搜索进入文件菜单不被邻行抢焦；删除唯一命中后可直接按回车查看全部', (t) async {
      final screen = await Evidence.mount(t, ProjectExample(win7: aero), const .new(320, 603), scale: 1.55);
      await t.tap(at('search'));
      await t.pumpAndSettle();
      t.testTextInput.enterText('项目');
      await t.pumpAndSettle();
      final search = FocusManager.instance.primaryFocus!;
      final editor = t.state<InputState>(at('search'));
      const selected = TextSelection(baseOffset: 0, extentOffset: 2);
      editor.setSelection(selected);
      await t.pump();
      expect(label(t, 'count'), '2 个项目');
      await send(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      await send(t, LogicalKeyboardKey.delete);
      await send(t, LogicalKeyboardKey.escape);
      expect(label(t, 'count'), '1 个项目');
      expect(search.hasPrimaryFocus, isTrue);
      expect(t.testTextInput.hasAnyClients, isTrue);
      expect(editor.selection, selected);
      t.view.physicalSize = const Size(320, 280);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      await t.pumpAndSettle();
      await t.tap(at('项目预算.xlsx'), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      await send(t, LogicalKeyboardKey.contextMenu);
      await send(t, LogicalKeyboardKey.delete);
      expect(label(t, 'count'), '0 个项目');
      expect(editor.text, '项目');
      final all = find.byWidgetPredicate((w) => w is WinButton && w.child == '查看全部');
      expect(all.hitTestable(), findsOneWidget);
      expect(t.getBottomLeft(all).dy, lessThan(t.getTopLeft(at('count')).dy));
      if (aero) await Evidence.save(t, screen, 'win7-empty');
      await send(t, LogicalKeyboardKey.enter);
      expect(label(t, 'count'), '10 个项目');
      expect(editor.text, isEmpty);
      expect(t.takeException(), isNull);
    }, variant: windows);
  }
}
