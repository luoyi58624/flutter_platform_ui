import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';
import '../../cores/selection/support/selection.dart' show pressCommand;

/// 只延迟平台读写，快捷键、选区、菜单和输入框绑定走真实路径。
class _Editor {
  _Editor(this.tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.hasStrings') return {'value': true};
      if (call.method == 'Clipboard.setData') writes.add((call.arguments as Map)['text'] as String);
      if (call.method != 'Clipboard.getData' && call.method != 'Clipboard.setData') return null;
      final result = Completer<Object?>();
      requests.add(result);
      return result.future;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(focus.dispose);
  }
  final WidgetTester tester;
  final first = ValueNotifier('项目计划');
  final second = ValueNotifier('项目计划');
  final focus = FocusNode();
  final changes = <String>[];
  final writes = <String>[];
  final requests = <Completer<Object?>>[];
  final target = find.byType(Input);
  InputState get state => tester.state<InputState>(target);

  Future<void> show({bool disabled = false, bool readOnly = false, bool rebind = false, bool password = false}) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 280,
            child: Input(
              modelValue: rebind ? second : first,
              focusNode: focus,
              onChanged: changes.add,
              style: const Style(height: 44, fontSize: 18),
              disabled: disabled,
              readOnly: readOnly,
              obscureText: password,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> open() async {
    await show();
    focus.requestFocus();
    await tester.pump();
    state.setSelection(const TextSelection(baseOffset: 4, extentOffset: 2));
    await tester.pump();
  }

  Future<Completer<Object?>> press(LogicalKeyboardKey key) async {
    final count = requests.length;
    await pressCommand(tester, key);
    expect(requests, hasLength(count + 1));
    return requests.last;
  }
}

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);
  testWidgets('剪切在平台确认后才替换，失败不改选区、撤销历史或模型；重建不应打断成功剪切', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    final original = state.selection;
    final cut = await editor.press(.keyX);
    expect(editor.writes, ['计划']);
    expect(editor.changes, isEmpty);
    expect(state.canUndo, isFalse);
    cut.completeError(PlatformException(code: 'clipboard_busy'));
    await tester.pump();
    expect(state.selection, original);
    expect(state.text, '项目计划');
    expect(state.canUndo, isFalse);
    expect(editor.changes, isEmpty);
    final retry = await editor.press(.keyX);
    await editor.show();
    retry.complete();
    await tester.pump();
    expect(editor.changes, ['项目']);
    expect(editor.first.value, '项目');
    expect(state.undo(), isTrue);
    expect(state.text, '项目计划');
    expect(state.selection, original);
    expect(state.canUndo, isFalse);
  }, variant: desktop);

  testWidgets('两次粘贴先后返回，只接受最后一次请求；撤销恢复最初反向选区', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    final original = state.selection;
    final old = await editor.press(.keyV);
    final next = await editor.press(.keyV);
    old.complete({'text': '旧'});
    await tester.pump();
    next.complete({'text': '进度\n'});
    await tester.pump();
    expect(editor.changes, ['项目进度']);
    expect(state.undo(), isTrue);
    expect(state.selection, original);
    expect(state.canUndo, isFalse);
    final denied = await editor.press(.keyV);
    denied.completeError(PlatformException(code: 'clipboard_denied'));
    await tester.pump();
    expect(state.selection, original);
    expect(state.canRedo, isTrue);
  }, variant: desktop);

  testWidgets('等待粘贴或剪切时选区曾改变，即使范围复原也不能再回写', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    final original = state.selection;
    for (final key in [LogicalKeyboardKey.keyV, LogicalKeyboardKey.keyX]) {
      final request = await editor.press(key);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(state.selection.isCollapsed, isTrue);
      state.setSelection(original);
      request.complete({'text': '旧'});
      await tester.pump();
      expect(state.selection, original);
      expect(state.canUndo, isFalse);
      expect(editor.changes, isEmpty);
    }
  }, variant: desktop);

  testWidgets('粘贴等待读取时开始同文组字，即使偏移未动也不能覆盖输入法或回写模型', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    final original = state.selection;
    final request = await editor.press(.keyV);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(text: state.text, selection: original, composing: const TextRange(start: 2, end: 4)),
    );
    await tester.pump();
    expect(state.isComposing, isTrue);
    expect(state.selection, original);
    request.complete({'text': '旧'});
    await tester.pump();
    expect(state.isComposing, isTrue);
    expect(state.text, '项目计划');
    expect(state.undo(), isTrue);
    expect(state.isComposing, isFalse);
    expect(state.selection, original);
    expect(editor.changes, isEmpty);
    expect(state.canUndo, isFalse);
  }, variant: desktop);

  testWidgets('剪切等待期间改为密码或移除输入框，不再删除；密码区不能发起复制剪切', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final request = await editor.press(.keyX);
    await editor.show(password: true);
    request.complete();
    await tester.pump();
    editor.state.selectAll();
    await pressCommand(tester, .keyC);
    await pressCommand(tester, .keyX);
    expect(editor.writes, ['计划']);
    await editor.open();
    final lateCut = await editor.press(.keyX);
    await tester.pumpWidget(const SizedBox.shrink());
    lateCut.complete();
    await tester.pump();
    expect(editor.changes, isEmpty);
    expect(editor.first.value, '项目计划');
  }, variant: desktop);

  testWidgets('鼠标拖选期间换绑，旧手势后续移动、抬起和延迟剪切都不作用于新记录', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    Offset point(int offset) => state.rectAtOffset(offset, global: true)!.center;
    final mouse = await tester.startGesture(point(0), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await mouse.moveTo(point(2));
    await tester.pump();
    expect(state.selection, const TextSelection(baseOffset: 0, extentOffset: 2));
    final request = await editor.press(.keyX);
    expect(editor.writes, ['项目']);
    await editor.show(rebind: true);
    await mouse.moveTo(point(3));
    await mouse.up();
    await mouse.removePointer();
    request.complete();
    await tester.pump();
    expect(editor.state, same(state));
    expect(state.selection, const TextSelection.collapsed(offset: 4));
    expect(state.canUndo, isFalse);
    expect(editor.changes, isEmpty);
    expect(editor.second.value, '项目计划');
  }, variant: desktop);

  testWidgets('平台等待中短暂只读、禁用、换绑同值模型，权限恢复后旧命令仍然失效', (tester) async {
    final editor = _Editor(tester);
    await editor.open();
    final state = editor.state;
    final original = state.selection;
    for (final key in [LogicalKeyboardKey.keyV, LogicalKeyboardKey.keyX]) {
      for (final mode in ['readOnly', 'disabled', 'rebind']) {
        await editor.open();
        final request = await editor.press(key);
        await editor.show(readOnly: mode == 'readOnly', disabled: mode == 'disabled', rebind: mode == 'rebind');
        await editor.show(rebind: mode == 'rebind');
        expect(editor.state, same(state));
        state.setSelection(original);
        request.complete({'text': '旧'});
        await tester.pump();
        expect(state.text, '项目计划', reason: mode);
        expect(editor.first.value, '项目计划');
        expect(editor.second.value, '项目计划');
        expect(editor.changes, isEmpty);
        expect(state.canUndo, isFalse);
      }
    }
  }, variant: desktop);

  testWidgets('桌面右键菜单临时接管焦点不废弃剪切，等待期间换绑则不得改动新记录', (tester) async {
    final editor = _Editor(tester);
    for (final rebind in [true, false]) {
      await editor.open();
      final state = editor.state;
      state.selectAll();
      await tester.pump();
      await tester.tapAt(
        tester.getTopLeft(editor.target) + const Offset(16, 22),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(editor.focus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(editor.writes.last, '项目计划');
      if (rebind) {
        await editor.show(rebind: true);
        state.selectAll();
      }
      editor.requests.last.complete();
      await tester.pump();
      expect(editor.second.value, '项目计划');
      expect(editor.first.value, rebind ? '项目计划' : '');
      expect(editor.changes, rebind ? <String>[] : ['']);
    }
  }, variant: desktop);
}
