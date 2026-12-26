import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../../selection/support/el_test_app.dart';
import '../../selection/support/selection.dart' show participantRange;
import '../support/selection_probe.dart';

/// 编辑器与文档选区的分工：
///
/// - 可编辑正文整体参与外层文档，编辑器内起手的拖选只作用于本地选区
/// - 只读时编辑器建立自己的文档根，按全文偏移参与：放在其他文档里时并入外层，由外层处理选择；
///   编辑器照常持焦并处理快捷键，全选、复制都取编辑器全文，只是不能写、不连接输入法
///
/// 可编辑正文与密码框用裸输入（原子成员），只读正文用 CoreEditor（全文成员）。

const _headKey = ValueKey('head');
const _tailKey = ValueKey('tail');

Widget _host(Widget child) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: child,
  ),
);

Widget _editor(
  EditorProbe controller, {
  FocusNode? focusNode,
  bool readOnly = true,
  bool obscure = false,
  double height = 40,
  bool selectionExtendToLineEnd = false,
}) => Div(
  style: Style(width: 300, height: height),
  child: Div(
    style: Style(fontSize: 10, color: Color(0xff000000)),
    child: readOnly && !obscure
        ? controller.editor(
            readOnly: readOnly,
            selectionExtendToLineEnd: selectionExtendToLineEnd,

            focusNode: focusNode,
            style: EditingStyle(),
          )
        : controller.editableText(
            readOnly: readOnly,
            selectionExtendToLineEnd: selectionExtendToLineEnd,

            focusNode: focusNode,
            style: EditingStyle(),
            obscureText: obscure,
          ),
  ),
);

Widget _document(SelectionController outer, Widget editor) => DocsSelection(
  controller: outer,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Div(key: _headKey, child: 'head text'),
      editor,
      const Div(key: _tailKey, child: 'tail text'),
    ],
  ),
);

Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(Offset.lerp(from, to, 0.5)!);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _mouseClicks(WidgetTester tester, Offset position, int count) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  for (var index = 0; index < count; index++) {
    await gesture.down(position);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 40));
  }
  await gesture.removePointer();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pressCommand(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

Finder get _editors => find.byWidgetPredicate((widget) => widget is Editable);

Offset _editorAt(WidgetTester tester, Offset local) => tester.getTopLeft(_editors.first) + local;

List<RenderEditableLine> _lines(WidgetTester tester) =>
    tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList()
      ..sort((a, b) => a.index.compareTo(b.index));

EditableScope _scope(WidgetTester tester) => _lines(tester).first.scope;

String? Function() _mockClipboard(WidgetTester tester) {
  String? clipboard;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
    if (call.method == 'Clipboard.getData') return {'text': clipboard};
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return () => clipboard;
}

String _longText([int count = 200]) => List<String>.generate(count, (index) => 'readonly-line-$index').join('\n');

void main() {
  testWidgets('桌面编辑器无选区时，剪切和复制置灰但与可用命令等高', (tester) async {
    final editor = EditorProbe(text: 'weekend plan');
    addTearDown(editor.dispose);
    await tester.pumpWidget(_host(_editor(editor, readOnly: false)));
    await tester.tapAt(
      _editorAt(tester, const Offset(16, 5)),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();

    final items = tester.widget<Menu>(find.byType(Menu)).items;
    expect(items.map((item) => item.shortcut), [Shortcut.cut, Shortcut.copy, Shortcut.paste, Shortcut.selectAll]);
    expect(items.map((item) => item.disabled), [true, true, false, false]);
    final rows = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.role == SemanticsRole.menuItem);
    final height = tester.getSize(rows.at(2)).height;
    expect(height, greaterThanOrEqualTo(26));
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final row = rows.at(i);
      expect(tester.getSize(row).height, height, reason: item.shortcut!.label);
      final style = tester.renderObject<RenderDiv>(row).committedResolvedStyle;
      final color = item.disabled ? const Color(0xff92929a) : const Color(0xff242429);
      expect(style.textStyle.color, color);
      if (item.disabled) expect(style.inheritedBox.iconColor, color);
      final key = find.byWidgetPredicate((w) => w is Div && w.child == item.shortcut!.label);
      final shortcut = tester.renderObject<RenderDiv>(key).committedResolvedStyle;
      expect(shortcut.textStyle.color, color.withValues(alpha: .54));
    }
    await tester.pumpWidget(const Div());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('桌面选区菜单接管键盘，Esc 恢复编辑焦点，回车复制原选区', (tester) async {
    final clipboard = _mockClipboard(tester);
    final focus = FocusNode();
    final otherFocus = FocusNode();
    final other = EditorProbe(text: 'other');
    addTearDown(otherFocus.dispose);
    addTearDown(other.dispose);
    final editor = EditorProbe(text: 'selected');
    addTearDown(focus.dispose);
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            _editor(editor, readOnly: false, focusNode: focus),
            const Div(style: Style(height: 300)),
            _editor(other, readOnly: false, focusNode: otherFocus),
          ],
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    editor.selectAll();
    await tester.pump();
    final selection = editor.selection;
    final menu = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.role == SemanticsRole.menu);
    Future<void> open() async {
      await tester.tapAt(
        _editorAt(tester, const Offset(16, 5)),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
      expect(focus.hasFocus, isFalse);
      expect(_scope(tester).selectionVisible, isTrue);
      expect(editor.selection, selection);
    }

    await open();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(focus.hasFocus, isTrue);
    expect(editor.selection, selection);
    await open();
    // 菜单打开时焦点落在菜单域，第一次下移到剪切，第二次到复制。
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(clipboard(), 'selected');
    expect(editor.text, 'selected');
    expect(menu, findsNothing);
    expect(focus.hasFocus, isTrue);
    await open();
    await tester.tap(_editors.last, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(otherFocus.hasFocus, isTrue);
    await tester.pumpWidget(const Div());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('文档随返回转场同帧重挂时保留两个编辑器的范围，实际移除时注销', (tester) async {
    final outer = SelectionController();
    final readOnly = EditorProbe(text: 'readonly source');
    final editable = EditorProbe(text: 'editable example');
    addTearDown(outer.dispose);
    addTearDown(readOnly.dispose);
    addTearDown(editable.dispose);
    final stage = GlobalKey();
    var generation = 0;
    var showEditors = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Div(
              key: ValueKey(generation),
              style: Style(transform: Transform.translate(48.0 * generation, 0)),
              child: DocsSelection(
                key: stage,
                controller: outer,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showEditors) _editor(readOnly),
                    const Div(key: _headKey, child: 'head text'),
                    if (showEditors) _editor(editable, readOnly: false),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final editors = _editors;
    final from = tester.getTopLeft(editors.first) + readOnly.rectAtOffset(2)!.centerLeft;
    final to = tester.getBottomLeft(editors.last) + const Offset(32, 8);
    await _mouseDrag(tester, from, to);
    final readOnlyScope = _lines(tester).firstWhere((line) => identical(line.scope.buffer, readOnly.buffer)).scope;
    final editableScope = _lines(tester).firstWhere((line) => identical(line.scope.buffer, editable.buffer)).scope;
    final readOnlyRange = TextRange(start: 2, end: readOnly.length);
    final editableRange = TextRange(start: 0, end: editable.length);
    const selected = 'adonly source\nhead text\neditable example';
    expect(outer.text, selected);
    expect(readOnlyScope.documentSelection, readOnlyRange);
    expect(editableScope.documentSelection, editableRange);

    final element = stage.currentContext;
    final render = element!.findRenderObject();
    rebuild(() => generation++);
    await tester.pump();
    expect(stage.currentContext, same(element));
    expect(stage.currentContext!.findRenderObject(), same(render));
    expect(readOnlyScope.documentSelection, readOnlyRange);
    expect(editableScope.documentSelection, editableRange);
    expect(outer.text, selected);

    rebuild(() => showEditors = false);
    await tester.pumpAndSettle();
    expect(readOnlyScope.documentSelection, isNull);
    expect(editableScope.documentSelection, isNull);
    expect(outer.text, 'head text');
  });

  group('只读编辑器的文档选区', () {
    testWidgets('单独使用：按下即持焦但不连接输入法，Ctrl+A 全选全文并复制', (tester) async {
      final clipboard = _mockClipboard(tester);
      final text = _longText();
      final editable = EditorProbe(text: text);
      final focusNode = FocusNode();
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(_host(_editor(editable, focusNode: focusNode)));

      await _mouseClicks(tester, _editorAt(tester, const Offset(5, 5)), 1);
      expect(focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isFalse, reason: '只读不弹键盘');

      await _pressCommand(tester, LogicalKeyboardKey.keyA);
      expect(_scope(tester).documentSelection, TextRange(start: 0, end: text.length));
      expect(_lines(tester).length, lessThan(200), reason: '只挂载视口附近的行，全选仍覆盖全文');
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), text);
      expect(editable.selection.isCollapsed, isTrue, reason: '文档选区不改写编辑器自己的选区');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(_scope(tester).documentSelection, isNull);
      await tester.pumpWidget(const Div());
    });

    testWidgets('端点所在行滚出视口并被回收后照常全选、复制、拖选', (tester) async {
      final clipboard = _mockClipboard(tester);
      final text = _longText();
      final editable = EditorProbe(text: text);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_editor(editable, height: 120)));

      await _mouseDrag(tester, _editorAt(tester, const Offset(1, 5)), _editorAt(tester, const Offset(42, 5)));
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 4));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(_editorAt(tester, const Offset(50, 60))));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 1200)));
      await tester.pumpAndSettle();
      expect(_lines(tester).first.index, greaterThan(0), reason: '选区所在的首行已回收');

      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), 'read');
      await _pressCommand(tester, LogicalKeyboardKey.keyA);
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), text);

      // 在视口中部拖选，避开贴边自动滚动。
      await _mouseDrag(tester, _editorAt(tester, const Offset(1, 60)), _editorAt(tester, const Offset(42, 60)));
      final range = _scope(tester).documentSelection!;
      expect(range.end - range.start, 4, reason: '在当前可见行重新拖选');
      expect(range.start, greaterThan(0));
      await tester.pumpWidget(const Div());
    });

    testWidgets('单独使用：在正文里拖选建立文档选区，不改写编辑器选区', (tester) async {
      final clipboard = _mockClipboard(tester);
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_editor(editable)));

      await _mouseDrag(tester, _editorAt(tester, const Offset(1, 5)), _editorAt(tester, const Offset(42, 15)));
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 13));
      expect(editable.selection.isCollapsed, isTrue);
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), 'line-one\nline');
      await tester.pumpWidget(const Div());
    });

    testWidgets('只读不能写：按键与粘贴都不改变正文', (tester) async {
      _mockClipboard(tester);
      final editable = EditorProbe(text: 'fixed');
      final focusNode = FocusNode();
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(_host(_editor(editable, focusNode: focusNode)));
      await _mouseClicks(tester, _editorAt(tester, const Offset(5, 5)), 1);
      expect(focusNode.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _pressCommand(tester, LogicalKeyboardKey.keyV);
      await _pressCommand(tester, LogicalKeyboardKey.keyX);
      await tester.pump();
      expect(editable.text, 'fixed');
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.pumpWidget(const Div());
    });

    testWidgets('并入外层文档：外层起手拖入只读编辑器，选中部分正文', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable))));

      final head = tester.getRect(find.byKey(_headKey));
      await _mouseDrag(tester, head.centerLeft + const Offset(1, 0), _editorAt(tester, const Offset(42, 15)));
      expect(outer.text, 'head text\nline-one\nline');
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 13));
      expect(editable.selection.isCollapsed, isTrue);
      await tester.pumpWidget(const Div());
    });

    testWidgets('并入外层文档：编辑器内起手由外层处理，可以拖出到外层内容', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      final focusNode = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, focusNode: focusNode))));

      final tail = tester.getRect(find.byKey(_tailKey));
      await _mouseDrag(tester, _editorAt(tester, const Offset(52, 15)), tail.centerRight - const Offset(1, 0));
      expect(outer.text, 'two\ntail text');
      expect(_scope(tester).documentSelection, const TextRange(start: 14, end: 17));
      expect(focusNode.hasFocus, isTrue, reason: '按在编辑器上，焦点留在编辑器');
      await tester.pumpWidget(const Div());
    });

    testWidgets('并入外层文档：编辑器持焦时 Ctrl+A 只选中编辑器全文，Ctrl+C 复制全文，Esc 清除', (tester) async {
      final clipboard = _mockClipboard(tester);
      final text = _longText();
      final outer = SelectionController();
      final editable = EditorProbe(text: text);
      final focusNode = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, focusNode: focusNode))));

      await _mouseClicks(tester, _editorAt(tester, const Offset(5, 5)), 1);
      expect(focusNode.hasFocus, isTrue);
      await _pressCommand(tester, LogicalKeyboardKey.keyA);
      expect(outer.text, text, reason: '全选是选中编辑器自身，不是外层整个文档');
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), text);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(outer.hasSelection, isFalse);
      expect(_scope(tester).documentSelection, isNull);

      // 回到外层内容后全选整个文档，编辑器作为一个整体参与。
      await _mouseClicks(tester, tester.getCenter(find.byKey(_headKey)), 1);
      await _pressCommand(tester, LogicalKeyboardKey.keyA);
      expect(outer.text, 'head text\n$text\ntail text');
      await tester.pumpWidget(const Div());
    });

    testWidgets('并入外层文档：双击选词、三击选整行', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable))));

      await _mouseClicks(tester, _editorAt(tester, const Offset(15, 5)), 2);
      expect(outer.text, 'line');
      await _mouseClicks(tester, _editorAt(tester, const Offset(15, 15)), 3);
      expect(outer.text, 'line-two');
      expect(_scope(tester).documentSelection, const TextRange(start: 9, end: 17));
      await tester.pumpWidget(const Div());
    });

    for (final clicks in [1, 2, 3]) {
      testWidgets('源码内 $clicks 击拖到块外再反向，滚动始终保留最初的字符或单位', (tester) async {
        final outer = SelectionController();
        final scroll = ScrollController();
        final text = _longText();
        final editable = EditorProbe(text: text, scrollController: scroll);
        addTearDown(outer.dispose);
        addTearDown(editable.dispose);
        addTearDown(scroll.dispose);
        await tester.pumpWidget(_host(_document(outer, _editor(editable, height: 120))));
        await tester.pumpAndSettle();
        final scope = _scope(tester);
        final line = editable.lineRange(2);
        final word = text.indexOf('line', line.start);
        final offset = word + 2;
        final unit = switch (clicks) {
          1 => TextRange.collapsed(offset),
          2 => TextRange(start: word, end: word + 4),
          _ => TextRange(start: line.start, end: line.end + 1),
        };
        final origin = _editorAt(tester, editable.rectAtOffset(offset)!.centerLeft);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        for (var i = 1; i < clicks; i++) {
          await mouse.down(origin);
          await tester.pump(const Duration(milliseconds: 20));
          await mouse.up();
          await tester.pump(const Duration(milliseconds: 40));
        }
        await mouse.down(origin);
        await tester.pump();
        await mouse.moveTo(_editorAt(tester, const Offset(65, 75)));
        await tester.pump();
        expect(scope.documentSelection!.start, unit.start);

        await mouse.moveTo(tester.getCenter(find.byKey(_tailKey)));
        for (var i = 0; i < 16; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(scroll.offset, greaterThan(120), reason: '直接越过代码区也应继续滚动按下时的视口');
        expect(scope.documentSelection, TextRange(start: unit.start, end: text.length));

        final middle = _editorAt(tester, const Offset(45, 60));
        await mouse.moveTo(middle);
        await tester.pump();
        final range = scope.documentSelection!;
        expect(range.start, unit.start);
        expect(range.end, greaterThan(line.end + 40));
        expect(outer.text, text.substring(unit.start, range.end));

        await mouse.moveTo(tester.getTopLeft(find.byKey(_headKey)) + const Offset(2, 4));
        await tester.pump(const Duration(milliseconds: 16));
        expect(scope.documentSelection, TextRange(start: 0, end: unit.end));
        expect(outer.text, endsWith(text.substring(0, unit.end)));
        await mouse.up();
        await mouse.removePointer();
        final stopped = scroll.offset;
        await tester.pump(const Duration(milliseconds: 150));
        expect(scroll.offset, stopped);
        expect(editable.selection.isCollapsed, isTrue);
        await tester.pumpWidget(const Div());
      });
    }

    testWidgets('鼠标按住但尚未拖选时滚走起点，移动只落光标，下一次拖选恢复', (tester) async {
      final outer = SelectionController();
      final scroll = ScrollController();
      final editable = EditorProbe(text: _longText(), scrollController: scroll);
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, height: 120))));
      await tester.pumpAndSettle();
      final origin = _editorAt(tester, const Offset(25, 23));
      final end = _editorAt(tester, const Offset(85, 65));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.down(origin);
      await tester.pump();
      scroll.jumpTo(90);
      await tester.pump();
      await mouse.moveTo(end);
      await tester.pump();
      await mouse.moveTo(end + const Offset(18, 0));
      await mouse.up();
      await mouse.removePointer();
      expect(outer.text, isNull);
      await tester.pump(const Duration(milliseconds: 550));
      await _mouseDrag(tester, origin, end);
      expect(outer.hasSelection, isTrue);
      await tester.pumpWidget(const Div());
    });

    testWidgets('按词拖选时替换同长度源码，后续移动不会把旧词边界套给新内容', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'alpha bravo charlie');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable))));
      Offset at(int offset) => _editorAt(tester, editable.rectAtOffset(offset)!.centerLeft);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      final origin = at(8);
      await mouse.down(origin);
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 35));
      await mouse.down(origin);
      await mouse.moveTo(at(17));
      await tester.pump();
      expect(outer.text, 'bravo charlie');
      editable.text = 'DELTA ECHOX FOXTROT';
      await tester.pump();
      await mouse.moveTo(at(2));
      await mouse.up();
      await mouse.removePointer();
      await tester.pump();
      expect(_scope(tester).documentSelection, isNull);
      expect(outer.text, isNull);
      await tester.pumpWidget(const Div());
    });

    testWidgets('Shift 点击从上次单击的位置扩选并可反向越过它', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'alpha bravo charlie');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable))));
      Offset at(int offset) => _editorAt(tester, editable.rectAtOffset(offset)!.centerLeft);
      await _mouseClicks(tester, at(6), 1);
      expect(outer.text, isNull);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _mouseClicks(tester, at(11), 1);
      expect(outer.text, 'bravo');
      await _mouseClicks(tester, at(1), 1);
      expect(outer.text, 'lpha ');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpWidget(const Div());
    });

    testWidgets('只读密码编辑器的复制内容是等长掩码', (tester) async {
      final clipboard = _mockClipboard(tester);
      final outer = SelectionController();
      final editable = EditorProbe(text: 'secret');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, obscure: true))));
      outer.selectAll();
      await tester.pump();
      expect(outer.text, isNot(contains('secret')));
      await outer.copy();
      expect(clipboard(), isNot(contains('secret')));
      await tester.pumpWidget(const Div());
    });

    testWidgets('正文被替换后撤下文档选区', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable))));
      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'head text\nline-one\nline-two\ntail text');

      editable.text = 'replaced';
      await tester.pump();
      await tester.pump();
      expect(_scope(tester).documentSelection, isNull);
      expect(outer.text, isNot(contains('line-')));
      expect(outer.text, isNot(contains('replaced')));
      await tester.pumpWidget(const Div());
    });

    testWidgets('切换只读与可编辑后，正文保持参与外层文档全选', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      var readOnly = true;
      late StateSetter rebuild;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return _document(outer, _editor(editable, readOnly: readOnly));
            },
          ),
        ),
      );
      outer.selectAll();
      await tester.pump();
      expect(outer.text, contains('line-one'));

      rebuild(() => readOnly = false);
      await tester.pump();
      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'head text\nline-one\nline-two\ntail text');

      rebuild(() => readOnly = true);
      await tester.pump();
      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'head text\nline-one\nline-two\ntail text');
      await tester.pumpWidget(const Div());
    });
  });

  group('可编辑编辑器的局部选区', () {
    testWidgets('外部文档全选保留编辑器正在组合的文本和本地输入选区', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'text');
      final focus = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false, focusNode: focus))));
      focus.requestFocus();
      await tester.pump();
      editable.applyInput(
        0,
        0,
        'ni',
        selection: const TextSelection.collapsed(offset: 2),
        composing: const TextRange(start: 0, end: 2),
      );
      await tester.pump();
      final inputValue = editable.value;

      outer.selectAll();
      await tester.pump();
      expect(_scope(tester).documentSelection, TextRange(start: 0, end: editable.length));
      expect(editable.value, inputValue);
      expect(editable.hasActiveImeComposition, isTrue);
      expect(focus.hasFocus, isTrue);
      await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
    });

    testWidgets('编辑器内起手拖出编辑器只改编辑器自己的选区，外层文档不受影响', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false))));
      outer.selectAll();
      await tester.pump();
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 17));

      final tail = tester.getRect(find.byKey(_tailKey));
      final mouse = await tester.startGesture(_editorAt(tester, const Offset(1, 5)), kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 17));
      await mouse.moveTo(tail.centerRight);
      await tester.pump();
      expect(editable.selection.isCollapsed, isFalse);
      expect(editable.selection.start, 0);
      expect(outer.hasSelection, isFalse, reason: '内部出不去');
      expect(_scope(tester).documentSelection, isNull);
      await mouse.up();
      await tester.pumpWidget(const Div());
    });

    testWidgets('可编辑正文上触摸滚动保留文档选区，长按选词接管选区', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'alpha beta');
      final scroll = ScrollController();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _host(
          Div(
            style: Style(height: 160),
            child: Scroll(
              controller: scroll,
              children: [
                Column(
                  children: [
                    _document(outer, _editor(editable, readOnly: false, height: 120)),
                    const Div(style: Style(height: 400)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      outer.selectAll();
      await tester.pump();
      final selected = outer.text;
      expect(selected, contains('alpha beta'));
      final touch = await tester.startGesture(_editorAt(tester, const Offset(20, 65)));
      await tester.pump(const Duration(milliseconds: 120));
      expect(outer.text, selected);
      await touch.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 100));
      await touch.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 100));
      await touch.up();
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(outer.text, selected);

      scroll.jumpTo(0);
      await tester.pump();
      final hold = await tester.startGesture(_editorAt(tester, const Offset(15, 5)));
      await tester.pump(const Duration(milliseconds: 700));
      expect(outer.text, isNull);
      expect(editable.selection.textInside(editable.text), 'alpha');
      await hold.up();
      await tester.pumpWidget(const Div());
    });

    testWidgets('从两侧拖到输入框内部停在边界，跨过才选中整个当前值', (tester) async {
      final outer = SelectionController();
      final clipboard = _mockClipboard(tester);
      final focus = FocusNode();
      const localSelection = TextSelection(baseOffset: 2, extentOffset: 6);
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false, focusNode: focus))));
      editable.setSelection(localSelection);
      await tester.pump();

      final head = tester.getRect(find.byKey(_headKey));
      final tail = tester.getRect(find.byKey(_tailKey));

      final from = head.centerLeft + const Offset(1, 0);
      final to = tail.centerRight - const Offset(1, 0);
      final inside = _editorAt(tester, const Offset(45, 5));
      await _mouseDrag(tester, from, inside);
      expect(outer.text, 'head text');
      await _mouseDrag(tester, to, inside);
      expect(outer.text, 'tail text');
      for (final (start, end) in [(from, to), (to, from)]) {
        await _mouseDrag(tester, start, end);
        expect(_scope(tester).documentSelection, TextRange(start: 0, end: editable.length));
        await _pressCommand(tester, LogicalKeyboardKey.keyC);
        expect(clipboard(), 'head text\nline-one\nline-two\ntail text');
      }
      expect(editable.selection, localSelection, reason: '文档范围与输入框本地范围互不改写，页面拖选不能覆盖原有编辑选区');
      expect(focus.hasFocus, isFalse);
      expect(tester.testTextInput.hasAnyClients, isFalse);

      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'head text\nline-one\nline-two\ntail text');
      expect(_scope(tester).documentSelection, const TextRange(start: 0, end: 17));
      for (final value in ['更新后的输入值', '', '又有了内容']) {
        editable.text = value;
        await tester.pumpAndSettle();
        await _pressCommand(tester, LogicalKeyboardKey.keyC);
        expect(clipboard(), ['head text', if (value.isNotEmpty) value, 'tail text'].join('\n'));
      }
      await tester.pumpWidget(const Div());
    });

    testWidgets('可编辑的密码正文不参与外层文档全选', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'secret value');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false, obscure: true))));
      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'head text\ntail text');
      expect(_scope(tester).documentSelection, isNull);
      await _mouseDrag(tester, _editorAt(tester, const Offset(4, 5)), _editorAt(tester, const Offset(65, 5)));
      expect(outer.text, isNull, reason: '密码框接管本地拖选后也要撤下页面高亮');
      await tester.pumpWidget(const Div());
    });

    testWidgets('另一个浮层的可编辑正文不会加入锚点所在的文档', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'overlay text');
      final overlay = OverlayPortalController();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      await tester.pumpWidget(
        _host(
          DocsSelection(
            controller: outer,
            child: OverlayPortal(
              controller: overlay,
              overlayChildBuilder: (context) => Div(
                style: Style(alignment: Alignment.bottomLeft),
                child: _editor(editable, readOnly: false),
              ),
              child: const Div(child: 'page text'),
            ),
          ),
        ),
      );
      overlay.show();
      await tester.pump();
      expect(_editors, findsOneWidget);
      outer.selectAll();
      await tester.pump();
      expect(outer.text, 'page text');
      expect(_scope(tester).documentSelection, isNull);
      await tester.pumpWidget(const Div());
    });

    testWidgets('右键命中外层文档高亮时，编辑器保留自己的光标、文档负责复制', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final clipboard = _mockClipboard(tester);
      final focus = FocusNode();
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false, focusNode: focus))));
      editable.collapseTo(15);
      await tester.pump();
      outer.selectAll();
      await tester.pump();

      await tester.tapAt(
        _editorAt(tester, const Offset(16, 5)),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(editable.selection, const TextSelection.collapsed(offset: 15));
      expect(outer.text, 'head text\nline-one\nline-two\ntail text');
      expect(find.byType(Menu), findsOneWidget);
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), outer.text);
      await tester.pumpWidget(const Div());
    });
  });

  group('编辑选区的连续色带', () {
    const text = 'aaaa\nbbbb\ncccc\ndddd';

    testWidgets('整行连同换行符被选中时交出整个行盒，换行符补到行盒边缘', (tester) async {
      final editable = EditorProbe(text: text);
      addTearDown(editable.dispose);
      await tester.pumpWidget(_host(_editor(editable, readOnly: false, height: 80, selectionExtendToLineEnd: true)));
      final lines = _lines(tester);
      expect(lines, hasLength(4));

      final across = TextSelection(baseOffset: 2, extentOffset: 17);
      final first = lines[0].selectionBands(across)!;
      expect(first.fillsLine, isFalse);
      expect(first.rects.last.right, lines[0].size.width, reason: '换行符从行尾补到行盒边缘');
      expect(first.rects.first.left, closeTo(20, 0.01));
      for (final line in [lines[1], lines[2]]) {
        final bands = line.selectionBands(across)!;
        expect(bands.fillsLine, isTrue);
        expect(bands.rects.single, Offset.zero & line.size);
      }
      final last = lines[3].selectionBands(across)!;
      expect(last.fillsLine, isFalse);
      expect(last.rects.single.left, closeTo(0, 0.01));
      expect(last.rects.single.right, closeTo(20, 0.01));

      // 不含换行符的行内选区只覆盖文字；只选中换行符时只有行尾那一段。
      final inLine = lines[0].selectionBands(const TextSelection(baseOffset: 0, extentOffset: 4))!;
      expect(inLine.rects.single.right, closeTo(40, 0.01));
      expect(lines[1].selectionBands(const TextSelection(baseOffset: 0, extentOffset: 4)), isNull);
      final newline = lines[0].selectionBands(const TextSelection(baseOffset: 4, extentOffset: 5))!;
      expect(newline.rects.single.left, closeTo(40, 0.01));
      expect(newline.rects.single.right, lines[0].size.width);
      expect(lines[0].selectionBands(const TextSelection.collapsed(offset: 2)), isNull);
      await tester.pumpWidget(const Div());
    });

    testWidgets('编辑选区在正文下方画成一条连续路径，行本身不再逐行铺底', (tester) async {
      final editable = EditorProbe(text: text);
      final focusNode = FocusNode();
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        _host(_editor(editable, focusNode: focusNode, readOnly: false, height: 80, selectionExtendToLineEnd: true)),
      );
      focusNode.requestFocus();
      await tester.pump();
      editable.setSelection(const TextSelection(baseOffset: 2, extentOffset: 17));
      await tester.pump();

      final lines = _lines(tester);
      final layout = tester.allRenderObjects.whereType<RenderEditableLayout>().first;
      final color = lines.first.scope.config.selectionColor;
      Offset at(RenderEditableLine line, Offset local) => layout.globalToLocal(line.localToGlobal(local));
      final row = lines.first.size.height;

      expect(
        layout,
        paints..path(
          color: color,
          includes: [
            at(lines[0], Offset(25, row / 2)),
            at(lines[0], Offset(lines[0].size.width - 1, row / 2)),
            at(lines[1], Offset(lines[1].size.width - 1, row / 2)),
            // 相邻两行的交界处没有接缝。
            at(lines[2], Offset(lines[2].size.width / 2, 0)),
            at(lines[2], Offset(lines[2].size.width / 2, row - 0.5)),
            at(lines[3], Offset(5, row / 2)),
          ],
          excludes: [at(lines[0], Offset(5, row / 2)), at(lines[3], Offset(25, row / 2))],
        ),
      );
      for (final line in lines) {
        expect(line, isNot(paints..rect(color: color)), reason: '编辑选区不再由行逐行拼接');
      }
      await tester.pumpWidget(const Div());
    });

    testWidgets('编辑器自成绘制边界：光标闪烁只重绘光标叠层，选区变化才重绘色带', (tester) async {
      final editable = EditorProbe(text: text);
      final focusNode = FocusNode();
      addTearDown(editable.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(_host(_editor(editable, focusNode: focusNode, readOnly: false, height: 80)));
      focusNode.requestFocus();
      editable.setSelection(const TextSelection.collapsed(offset: 1));
      await tester.pump();
      final layout = tester.allRenderObjects.whereType<RenderEditableLayout>().first;
      expect(layout.isRepaintBoundary, isTrue);
      final lines = _lines(tester);
      final caret = editable.state.debugCaretLayer!;

      // 停在布局阶段，检查闪烁切换后哪些节点等待重绘。
      await tester.pump(const Duration(milliseconds: 500), EnginePhase.layout);
      expect(editable.state.debugCaretOpacity, 0);
      expect(caret.debugNeedsPaint, isTrue, reason: '闪烁重绘光标叠层');
      expect(layout.debugNeedsPaint, isFalse, reason: '光标闪烁不重绘整个编辑器');
      expect(lines.first.debugNeedsPaint, isFalse, reason: '光标闪烁不通知正文行');
      await tester.pump();

      editable.setSelection(const TextSelection(baseOffset: 1, extentOffset: 7));
      expect(layout.debugNeedsPaint, isTrue, reason: '选区范围变化重绘色带');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500), EnginePhase.layout);
      expect(layout.debugNeedsPaint, isFalse);
      await tester.pump();
      await tester.pumpWidget(const Div());
    });
  });

  group('文档选区补充合同（第十一节 F 组）', () {
    testWidgets('文档 Ctrl+A 时只读编辑器取全文，包含编辑器内滚出视口的行', (tester) async {
      final clipboard = _mockClipboard(tester);
      final text = _longText();
      final outer = SelectionController();
      final scroll = ScrollController();
      final editable = EditorProbe(text: text, scrollController: scroll);
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, height: 120))));
      await tester.pumpAndSettle();

      // 编辑器内部滚到中段：开头的行滚出上方，结尾的行从未进入视口。
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(_editorAt(tester, const Offset(50, 60))));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 600)));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(300));

      await _mouseClicks(tester, tester.getCenter(find.byKey(_headKey)), 1);
      await _pressCommand(tester, LogicalKeyboardKey.keyA);
      expect(outer.text, 'head text\n$text\ntail text');
      expect(participantRange(tester, _editors), TextRange(start: 0, end: text.length));
      await _pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), 'head text\n$text\ntail text');
      await tester.pumpWidget(const Div());
    });

    testWidgets('输入框：文档有选区时在框内点击确认后清除文档选区，仅按下不清除', (tester) async {
      final outer = SelectionController();
      final editable = EditorProbe(text: 'line-one\nline-two');
      final focus = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(editable.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_host(_document(outer, _editor(editable, readOnly: false, focusNode: focus))));
      outer.selectAll();
      await tester.pump();
      const all = 'head text\nline-one\nline-two\ntail text';
      expect(outer.text, all);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.down(_editorAt(tester, const Offset(25, 15)));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 200));
      expect(outer.text, all, reason: '仅按下还不构成点击，文档选区保留');
      expect(participantRange(tester, _editors), const TextRange(start: 0, end: 17));

      await mouse.up();
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.removePointer();
      await tester.pump(const Duration(milliseconds: 500));
      expect(outer.hasSelection, isFalse, reason: '在框内点击确认后清除文档选区');
      expect(participantRange(tester, _editors), isNull);
      expect(participantRange(tester, find.byKey(_headKey)), isNull);
      expect(focus.hasFocus, isTrue);
      expect(editable.selection.isCollapsed, isTrue);
      await tester.pumpWidget(const Div());
    });

    testWidgets('文档拖过输入框：整体高亮并复制整个当前值；密码框跳过', (tester) async {
      final clipboard = _mockClipboard(tester);
      const inputKey = ValueKey('input');
      const secretKey = ValueKey('secret');
      const localSelection = TextSelection(baseOffset: 2, extentOffset: 6);
      final outer = SelectionController();
      final input = EditorProbe(text: 'line-one\nline-two');
      final secret = EditorProbe(text: 'secret value');
      addTearDown(outer.dispose);
      addTearDown(input.dispose);
      addTearDown(secret.dispose);
      await tester.pumpWidget(
        _host(
          DocsSelection(
            controller: outer,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Div(key: _headKey, child: 'head text'),
                KeyedSubtree(key: inputKey, child: _editor(input, readOnly: false)),
                KeyedSubtree(key: secretKey, child: _editor(secret, readOnly: false, obscure: true)),
                const Div(key: _tailKey, child: 'tail text'),
              ],
            ),
          ),
        ),
      );
      input.setSelection(localSelection);
      await tester.pump();
      final head = tester.getRect(find.byKey(_headKey)).centerLeft + const Offset(1, 0);
      final tail = tester.getRect(find.byKey(_tailKey)).centerRight - const Offset(1, 0);
      const expected = 'head text\nline-one\nline-two\ntail text';

      for (final (from, to) in [(head, tail), (tail, head)]) {
        await _mouseDrag(tester, from, to);
        expect(outer.text, expected);
        expect(participantRange(tester, find.byKey(inputKey)), const TextRange(start: 0, end: 17), reason: '整体高亮');
        expect(participantRange(tester, find.byKey(secretKey)), isNull, reason: '密码框不参与文档选区');
        await _pressCommand(tester, LogicalKeyboardKey.keyC);
        expect(clipboard(), expected);
      }
      expect(clipboard(), isNot(contains('secret')));
      expect(input.selection, localSelection, reason: '文档范围与输入框本地范围互不改写，页面拖选不能覆盖原有编辑选区');
      await tester.pumpWidget(const Div());
    });
  });
}
