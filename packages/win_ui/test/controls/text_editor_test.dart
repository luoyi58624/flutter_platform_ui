import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder tracks() => find.byWidgetPredicate((w) => w is MetaData && w.metaData is WinScrollFrame);

  testWidgets('鼠标第二次按下即选词，按住拖动按整词扩选，松手保留范围', (t) async {
    final key = GlobalKey<InputState>();
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 120,
          child: WinTextEditor(key: key, value: 'alpha beta gamma'),
        ),
      ),
    );
    await t.pumpAndSettle();
    final editor = key.currentState!;
    Offset at(int i) => editor.rectsForRange(.new(start: i, end: i + 1), global: true).single.center;
    String selected() => editor.selection.textInside(editor.text);
    final point = at(2);
    await t.tapAt(point, kind: .mouse);
    await t.pump(const .new(milliseconds: 70));
    expect(selected(), isEmpty);
    final second = await t.startGesture(point, kind: .mouse);
    expect(selected(), 'alpha');
    await second.moveTo(at(7));
    await t.pump();
    expect(selected(), 'alpha beta');
    await second.up();
    await t.pump();
    expect(selected(), 'alpha beta');
  });

  testWidgets('短文档固定滚动槽，折行和换肤保留焦点、选区与撤销记录', (t) async {
    final key = GlobalKey<InputState>();
    final value = ValueNotifier('第一行\nabc');
    addTearDown(value.dispose);
    Future<void> build({bool wrap = false, bool dark = false, bool fixed = true}) async {
      await t.pumpWidget(
        WinStage.build(
          SizedBox(
            height: 142,
            child: WinTextEditor(
              key: key,
              modelValue: value,
              style: .new(softWrap: wrap),
              fixedScrollbars: fixed,
              autofocus: true,
            ),
          ),
          dark: dark,
        ),
      );
      await t.pumpAndSettle();
    }

    await build();
    expect(tracks(), findsNWidgets(3));
    expect(t.getSize(tracks().at(0)), const Size(17, 125));
    expect(t.getSize(tracks().at(1)), const Size(273, 17));
    final state = key.currentState!;
    state.insertText('123');
    const selection = TextSelection(baseOffset: 4, extentOffset: 7);
    state.setSelection(selection);
    await build(wrap: true, dark: true);
    expect(tracks(), findsOne);
    expect(state.focused, true);
    expect(state.selection, selection);
    expect(value.value, '第一行\nabc123');
    expect(state.undo(), true);
    expect(value.value, '第一行\nabc');
    await build(fixed: false);
    expect(tracks(), findsNothing);
    expect(state.redo(), true);
    expect(value.value, '第一行\nabc123');
    await t.pump();
  });

  testWidgets('双轴正文从禁用轨道变为活动，垂直步进、水平移动和切换折行可往返', (t) async {
    final key = GlobalKey<InputState>();
    Future<void> build({bool wrap = false}) async {
      await t.pumpWidget(
        WinStage.build(
          SizedBox(
            height: 150,
            child: WinTextEditor(
              key: key,
              style: .new(softWrap: wrap),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await build();
    final editor = key.currentState!;
    editor.insertText(List.filled(40, 'abcdefghij' * 7).join('\n'));
    editor.setSelection(const TextSelection.collapsed(offset: 0));
    await t.pumpAndSettle();
    final scroll = editor.scrollState!;
    expect(scroll.maxScrollExtent, greaterThan(500));
    scroll.jumpTo(0);
    await t.pumpAndSettle();
    await t.tapAt(t.getBottomRight(tracks().first) - const Offset(8, 8));
    await t.pumpAndSettle();
    expect(scroll.offset, closeTo(20, 1));
    expect(scroll.dimensionsOf(.horizontal)!.max, greaterThan(100));
    await t.tapAt(t.getBottomRight(tracks().at(1)) - const Offset(8, 8));
    await t.pumpAndSettle();
    expect(scroll.offset2D.dx, greaterThan(0));
    final height = scroll.maxScrollExtent;
    await build(wrap: true);
    expect(tracks(), findsOne);
    expect(scroll.maxScrollExtent, greaterThan(height));
    expect(scroll.dimensionsOf(.horizontal), isNull);
    await build();
    expect(tracks(), findsNWidgets(3));
    expect(scroll.maxScrollExtent, closeTo(height, 1));
    expect(editor.undo(), true);
    await t.pumpAndSettle();
    expect(scroll.offset2D, Offset.zero);
    expect(scroll.dimensionsOf(.horizontal)!.max, 0);
    expect(editor.text, isEmpty);
  });
}
