import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/ui.dart';

import 'support/evidence.dart';
import 'support/labels.dart';
import 'support/projects.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  final search = find.byKey(const Key('search'));
  final count = find.byKey(const Key('count'));
  setUpAll(Evidence.loadFonts);
  for (final aero in [true, false]) {
    testWidgets('Win${aero ? 7 : 10} 搜索跨断点保留组字；文件菜单随窗口重排，退出还原选区和输入连接', (t) async {
      final screen = await Evidence.mount(t, ProjectExample(win7: aero, dark: aero), const .new(1190, 710));
      await t.tap(search);
      await t.pumpAndSettle();
      final editor = t.state<InputState>(search);
      final focus = FocusManager.instance.primaryFocus!;
      t.testTextInput.enterText('项目');
      await t.pumpAndSettle();
      expect(t.widget<Text>(count).data, '2 个项目');
      const draft = TextEditingValue(
        text: '项目jihua',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 2, end: 7),
      );
      t.testTextInput.updateEditingValue(draft);
      await t.pumpAndSettle();
      for (final size in const [
        Size(840, 640),
        Size(640, 440),
        Size(610, 640),
        Size(320, 640),
        Size(480, 640),
        Size(912, 640),
      ]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        expect(t.state<InputState>(search), same(editor), reason: '$size');
        expect(editor.editingValue.value, draft);
        expect(focus.hasPrimaryFocus, isTrue);
        expect(t.testTextInput.hasAnyClients, isTrue);
        expect(t.widget<Text>(count).data, '2 个项目', reason: '未提交的组字不能参与筛选');
        if (!aero && size.width == 320) await Evidence.save(t, screen, 'win10-ime-narrow');
      }
      t.testTextInput.enterText('项目计划');
      await t.pumpAndSettle();
      expect(t.widget<Text>(count).data, '1 个项目');
      const selected = TextSelection(baseOffset: 2, extentOffset: 4);
      editor.setSelection(selected);
      await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyF);
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsOneWidget);
      t.view.physicalSize = const Size(810, 610);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(WinMenu), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(t.state<InputState>(search), same(editor));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(editor.selection, selected);
      expect(t.testTextInput.hasAnyClients, isTrue);
      expect(editor.undo(), isTrue);
      await t.pumpAndSettle();
      expect(t.widget<Text>(count).data, '2 个项目');
      if (aero) {
        // 菜单退出且撤销后，在窄窗口放大系统字号也不能丢失编辑焦点或已确认内容。
        t.view.physicalSize = const .new(320, 710);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        await t.pumpAndSettle();
        expect(t.state<InputState>(search), same(editor));
        expect(editor.text, '项目');
        expect(focus.hasPrimaryFocus, isTrue);
        expect(t.widget<Text>(count).data, '2 个项目');
        await Evidence.save(t, screen, 'win7-big-search');
      }
    }, variant: windows);

    testWidgets('Win${aero ? 7 : 10} 清除拼音后撤销只恢复已确认搜索，重做再次清空', (t) async {
      final screen = await Evidence.mount(t, ProjectExample(win7: aero, dark: !aero), const Size(320, 560));
      final editor = t.state<InputState>(search);
      await t.tap(search);
      await t.pumpAndSettle();
      t.testTextInput.enterText('项目');
      await t.pumpAndSettle();
      t.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '项目jihua',
          selection: TextSelection.collapsed(offset: 7),
          composing: TextRange(start: 2, end: 7),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<Text>(count).data, '2 个项目');
      final prefix = aero ? 'win7' : 'win10';
      await Evidence.save(t, screen, '$prefix-search-composing');
      await t.tap(find.bySemanticsLabel('清除').first);
      await t.pumpAndSettle();
      expect(editor.text, isEmpty);
      expect(editor.isComposing, isFalse);
      expect(t.testTextInput.hasAnyClients, isTrue);
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      await Evidence.save(t, screen, '$prefix-search-undo');
      expect(editor.text, '项目');
      expect(t.widget<Text>(count).data, '2 个项目');
      expect(editor.redo(), isTrue);
      await t.pumpAndSettle();
      expect(editor.text, isEmpty);
      expect(t.widget<Text>(count).data, isNot('2 个项目'));
    }, variant: windows);
  }

  testWidgets('320 宽两倍字号：两种外观标题仍可读，切换按钮保留完整读屏操作', (t) async {
    await Evidence.mount(t, const ProjectExample(), const Size(320, 710), scale: 2);
    final swap = find.byKey(const Key('swap'));
    for (final aero in [false, true]) {
      DeskLabels.expectFits(t, DeskLabels.text('文档'));
      expect(t.widget<WinButton>(swap).semanticLabel, aero ? '切到 Windows 10' : '切到 Windows 7');
      await t.tap(swap);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  }, variant: windows);
}
