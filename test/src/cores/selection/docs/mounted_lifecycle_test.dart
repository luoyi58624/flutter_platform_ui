import 'package:base_ui/src/cores/text/index.dart' show ElText;
import 'package:base_ui/base_ui.dart' show ElSelectionController, ElDocsSelection, ElStyle, ElView;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';

Widget _host(ElSelectionController selection, ValueNotifier<List<Widget>> children) => ElTestApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: ElDocsSelection(
      controller: selection,
      child: ValueListenableBuilder<List<Widget>>(
        valueListenable: children,
        builder: (_, value, _) => Column(mainAxisSize: MainAxisSize.min, children: value),
      ),
    ),
  ),
);

void main() {
  testWidgets('全选后展开和重新展开，选区补入两个端点之间的只读代码', (tester) async {
    const codeText = 'one\ntwo';
    final selection = ElSelectionController();
    final before = ElView(key: ValueKey('before'), child: 'before');
    final after = ElView(key: ValueKey('after'), child: 'after');
    final preview = SizedBox(
      key: const ValueKey('preview'),
      width: 200,
      height: 60,
      child: ElView(child: codeText),
    );
    final children = ValueNotifier<List<Widget>>([before, after]);
    addTearDown(selection.dispose);
    addTearDown(children.dispose);
    await tester.pumpWidget(_host(selection, children));
    await tester.pumpAndSettle();
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'before\nafter');

    children.value = [before, preview, after];
    await tester.pumpAndSettle();
    expect(selection.text, 'before\n$codeText\nafter');

    children.value = [before, after];
    await tester.pumpAndSettle();
    expect(selection.text, 'before\nafter');

    children.value = [before, preview, after];
    await tester.pumpAndSettle();
    expect(selection.text, 'before\n$codeText\nafter');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('嵌套全选后只补入原选区两端之间的新成员', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    final expanded = ValueNotifier(false);
    final nested = ElDocsSelection(
      controller: inner,
      child: ValueListenableBuilder<bool>(
        valueListenable: expanded,
        builder: (_, show, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ElText('inner start', key: ValueKey('start')),
            if (show) const ElText('inner inserted', key: ValueKey('inserted')),
            const ElText('inner end', key: ValueKey('end')),
            if (show) const ElText('after inner end', key: ValueKey('after-end')),
          ],
        ),
      ),
    );
    final children = ValueNotifier<List<Widget>>([const ElText('outside'), nested]);
    addTearDown(children.dispose);
    addTearDown(expanded.dispose);
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(_host(outer, children));
    await tester.pumpAndSettle();
    inner.selectAll();
    await tester.pump();
    expect(outer.text, 'inner start\ninner end');

    expanded.value = true;
    await tester.pumpAndSettle();
    expect(outer.text, 'inner start\ninner inserted\ninner end');
    expect(inner.text, outer.text);
  });

  for (final appendToParagraph in [false, true]) {
    testWidgets('桌面拖选后展开记录，补选新增正文并保留标题的部分选区 append=$appendToParagraph', (tester) async {
      const firstKey = ValueKey('first-heading');
      const lastKey = ValueKey('last-heading');
      final selection = ElSelectionController();
      final expanded = ValueNotifier(false);
      final section = Column(
        key: const ValueKey('section'),
        mainAxisSize: MainAxisSize.min,
        children: [
          ElView(
            key: firstKey,
            style: ElStyle(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
            child: 'first',
          ),
          if (!appendToParagraph) const ElText('body'),
          ValueListenableBuilder<bool>(
            valueListenable: expanded,
            builder: (_, show, _) {
              if (appendToParagraph) return ElText(show ? 'body\n\nextra details' : 'body');
              return show ? const ElText('extra details') : const SizedBox.shrink();
            },
          ),
        ],
      );
      final last = ElView(
        key: lastKey,
        style: ElStyle(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
        child: 'latest',
      );
      final children = ValueNotifier<List<Widget>>([section, last]);
      addTearDown(children.dispose);
      addTearDown(selection.dispose);
      addTearDown(expanded.dispose);
      await tester.pumpWidget(_host(selection, children));
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.byKey(firstKey)) - const Offset(10, 0);
      final end = tester.getCenter(find.byKey(lastKey));
      final mouse = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await mouse.moveTo(end);
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(selection.text, 'rst\nbody\nlat');

      expanded.value = true;
      await tester.pumpAndSettle();
      final paragraph = appendToParagraph ? 'body\n\nextra details' : 'body\nextra details';
      expect(selection.text, 'rst\n$paragraph\nlat');

      expanded.value = false;
      await tester.pumpAndSettle();
      expect(selection.text, 'rst\nbody\nlat');
    });
  }

  for (final reversed in [false, true]) {
    testWidgets('拖选跨段后展开选区首段，保留实际端点并补选段末内容 reversed=$reversed', (tester) async {
      const firstKey = ValueKey('first-paragraph');
      const lastKey = ValueKey('last-paragraph');
      const style = TextStyle(fontFamily: 'Ahem', fontSize: 20, height: 1);
      const suffix = '\n\nextra details';
      final selection = ElSelectionController();
      final firstExpanded = ValueNotifier(false);
      final lastExpanded = ValueNotifier(false);
      final children = ValueNotifier<List<Widget>>([
        ValueListenableBuilder<bool>(
          valueListenable: firstExpanded,
          builder: (_, show, _) => ElText(show ? 'first$suffix' : 'first', key: firstKey, style: style),
        ),
        const ElText('middle'),
        ValueListenableBuilder<bool>(
          valueListenable: lastExpanded,
          builder: (_, show, _) => ElText(show ? 'latest$suffix' : 'latest', key: lastKey, style: style),
        ),
      ]);
      addTearDown(selection.dispose);
      addTearDown(children.dispose);
      addTearDown(firstExpanded.dispose);
      addTearDown(lastExpanded.dispose);
      await tester.pumpWidget(_host(selection, children));
      await tester.pumpAndSettle();

      final first = tester.getCenter(find.byKey(firstKey)) - const Offset(10, 0);
      final last = tester.getCenter(find.byKey(lastKey));
      final mouse = await tester.startGesture(reversed ? last : first, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await mouse.moveTo(reversed ? first : last);
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(selection.text, 'rst\nmiddle\nlat');

      firstExpanded.value = true;
      await tester.pumpAndSettle();
      expect(selection.text, 'rst$suffix\nmiddle\nlat');

      firstExpanded.value = false;
      await tester.pumpAndSettle();
      expect(selection.text, 'rst\nmiddle\nlat');

      firstExpanded.value = true;
      lastExpanded.value = true;
      await tester.pumpAndSettle();
      expect(selection.text, 'rst$suffix\nmiddle\nlat');
    });
  }

  testWidgets('替换节点只移除其旧选区，仍挂载的相邻节点保持选中', (tester) async {
    final selection = ElSelectionController();
    final keep = ElView(key: ValueKey('keep'), child: 'keep');
    final children = ValueNotifier<List<Widget>>([ElView(key: ValueKey('old'), child: 'old'), keep]);
    addTearDown(selection.dispose);
    addTearDown(children.dispose);
    await tester.pumpWidget(_host(selection, children));
    await tester.pumpAndSettle();
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'old\nkeep');

    children.value = [ElView(key: ValueKey('new'), child: 'new'), keep];
    await tester.pumpAndSettle();
    expect(selection.text, 'keep');
    expect(selection.hasSelection, isTrue);
  });

  testWidgets('全部销毁后清空快照，新挂载节点不继承历史全选', (tester) async {
    final selection = ElSelectionController();
    final children = ValueNotifier<List<Widget>>([ElView(key: ValueKey('old'), child: 'old')]);
    addTearDown(selection.dispose);
    addTearDown(children.dispose);
    await tester.pumpWidget(_host(selection, children));
    await tester.pumpAndSettle();
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'old');
    children.value = [];
    await tester.pumpAndSettle();
    expect(selection.text, isNull);

    children.value = [ElView(key: ValueKey('new'), child: 'new')];
    await tester.pumpAndSettle();
    expect(selection.text, isNull);
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'new');
  });
}
