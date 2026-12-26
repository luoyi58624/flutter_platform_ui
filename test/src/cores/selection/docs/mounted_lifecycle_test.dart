import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';

Widget _host(SelectionController selection, ValueNotifier<List<Widget>> children) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: DocsSelection(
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
    final selection = SelectionController();
    final before = Div(key: ValueKey('before'), child: 'before');
    final after = Div(key: ValueKey('after'), child: 'after');
    final preview = Div(
      key: const ValueKey('preview'),
      style: Style(width: 200, height: 60),
      child: Div(child: codeText),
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
    await tester.pumpWidget(const Div());
  });

  testWidgets('嵌套全选后只补入原选区两端之间的新成员', (tester) async {
    final outer = SelectionController();
    final inner = SelectionController();
    final expanded = ValueNotifier(false);
    final nested = DocsSelection(
      controller: inner,
      child: ValueListenableBuilder<bool>(
        valueListenable: expanded,
        builder: (_, show, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('inner start', key: ValueKey('start')),
            if (show) const Text('inner inserted', key: ValueKey('inserted')),
            const Text('inner end', key: ValueKey('end')),
            if (show) const Text('after inner end', key: ValueKey('after-end')),
          ],
        ),
      ),
    );
    final children = ValueNotifier<List<Widget>>([const Text('outside'), nested]);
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
      final selection = SelectionController();
      final expanded = ValueNotifier(false);
      final section = Column(
        key: const ValueKey('section'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Div(
            key: firstKey,
            style: Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
            child: 'first',
          ),
          if (!appendToParagraph) const Text('body'),
          ValueListenableBuilder<bool>(
            valueListenable: expanded,
            builder: (_, show, _) {
              if (appendToParagraph) return Text(show ? 'body\n\nextra details' : 'body');
              return show ? const Text('extra details') : const Div(style: Style(width: 0, height: 0));
            },
          ),
        ],
      );
      final last = Div(
        key: lastKey,
        style: Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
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
      const style = Style(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1);
      const suffix = '\n\nextra details';
      final selection = SelectionController();
      final firstExpanded = ValueNotifier(false);
      final lastExpanded = ValueNotifier(false);
      final children = ValueNotifier<List<Widget>>([
        ValueListenableBuilder<bool>(
          valueListenable: firstExpanded,
          builder: (_, show, _) => Text(show ? 'first$suffix' : 'first', key: firstKey, style: style),
        ),
        const Text('middle'),
        ValueListenableBuilder<bool>(
          valueListenable: lastExpanded,
          builder: (_, show, _) => Text(show ? 'latest$suffix' : 'latest', key: lastKey, style: style),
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
    final selection = SelectionController();
    final keep = Div(key: ValueKey('keep'), child: 'keep');
    final children = ValueNotifier<List<Widget>>([Div(key: ValueKey('old'), child: 'old'), keep]);
    addTearDown(selection.dispose);
    addTearDown(children.dispose);
    await tester.pumpWidget(_host(selection, children));
    await tester.pumpAndSettle();
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'old\nkeep');

    children.value = [Div(key: ValueKey('new'), child: 'new'), keep];
    await tester.pumpAndSettle();
    expect(selection.text, 'keep');
    expect(selection.hasSelection, isTrue);
  });

  testWidgets('全部销毁后清空快照，新挂载节点不继承历史全选', (tester) async {
    final selection = SelectionController();
    final children = ValueNotifier<List<Widget>>([Div(key: ValueKey('old'), child: 'old')]);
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

    children.value = [Div(key: ValueKey('new'), child: 'new')];
    await tester.pumpAndSettle();
    expect(selection.text, isNull);
    selection.selectAll();
    await tester.pump();
    expect(selection.text, 'new');
  });
}
