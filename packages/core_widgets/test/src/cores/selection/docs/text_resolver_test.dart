import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show TextSelectionHandleType;
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart';

const _style = Style(fontSize: 20, lineHeight: 1);
const _a = 'Alpha', _b = 'Hello world', _c = 'Charlie';

/// 由测试逐条提交译文，真实走帧前调度、重排、选区和复制链路。
class _Words implements TextResolver {
  final _entries = <String, ValueNotifier<String>>{};

  @override
  ValueNotifier<String> resolve(String source) => _entries.putIfAbsent(source, () => ValueNotifier(source));

  void operator []=(String source, String result) => resolve(source).value = result;
}

class _Document {
  _Document(this.tester) {
    TextResolver.instance = words;
    addTearDown(selection.dispose);
  }

  final WidgetTester tester;
  final selection = SelectionController();
  final words = _Words();
  final probe = SelectionProbeControls();

  static Widget _line(String source) => Div(key: ValueKey(source), style: _style, child: source);

  Future<void> mount({GlobalKey<ScrollState>? scroll}) {
    final child = scroll == null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_line(_a), _line(_b), _line(_c)],
          )
        : Div(
            style: Style(width: 400, height: 200),
            child: Scroll(
              key: scroll,
              children: [
                VirtualList.recycler(
                  scrollCacheExtent: const .pixels(0),
                  itemCount: 100,
                  itemBuilder: (context, index) => ValueListenableBuilder<int>(
                    valueListenable: index,
                    builder: (_, value, _) => _line('row-$value'),
                  ),
                ),
              ],
            ),
          );
    return tester.pumpWidget(
      ElTestApp(
        selectionStyle: probe,
        home: Div(
          style: Style(alignment: Alignment.topLeft),
          child: SelectionArea(controller: selection, child: child),
        ),
      ),
    );
  }

  Finder line(String source) => find.byKey(ValueKey(source), skipOffstage: false);
  Offset point(String source, int offset) => caretPoint(tester, line(source), offset);
  TextRange? range(String source) => participantRange(tester, line(source));
}

void main() {
  void testDocument(String name, Future<void> Function(WidgetTester, _Document) run) {
    testWidgets(name, (tester) async {
      final doc = _Document(tester);
      try {
        await run(tester, doc);
      } finally {
        TextResolver.instance = null;
        await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
      }
    });
  }

  for (final reverse in [false, true]) {
    testDocument('整串替换：跨段选区保持连续，两个端点分别回到所在文本开头 reverse=$reverse', (tester, doc) async {
      final clipboard = mockClipboard(tester);
      await doc.mount();
      final first = doc.point(_a, 2), last = doc.point(_c, 3);
      await mouseDrag(tester, reverse ? last : first, reverse ? first : last);
      expect(doc.selection.text, 'pha\nHello world\nCha');

      doc.words[_b] = '你好世界';
      await tester.pump();
      expect(doc.range(_b), const TextRange(start: 0, end: 4));
      await doc.selection.copy();
      expect(clipboard(), 'pha\n你好世界\nCha');
      doc.words[_b] = '';
      await tester.pump();
      expect(doc.selection.text, 'pha\nCha');
      doc.words[_b] = '👋🏼';
      await tester.pump();
      expect(doc.selection.text, 'pha\n👋🏼\nCha');

      doc.words[_a] = 'First';
      await tester.pump();
      expect(doc.selection.text, 'First\n👋🏼\nCha', reason: '等长替换也移动端点');
      doc.words[_c] = '末尾';
      await tester.pump();
      expect(doc.range(_c), isNull);
      expect(doc.selection.text, 'First\n👋🏼\n', reason: '尾端回到第三段开头，仍跨过第二段的换行');
      TextResolver.instance = null;
      await tester.pump();
      expect(doc.selection.text, 'Alpha\nHello world\n');
    });
  }

  testDocument('全选以整段为边界；异步变长、空值、切换策略和还原都覆盖完整内容', (tester, doc) async {
    await doc.mount();
    doc.selection.selectAll();
    doc.words[_a] = '第一段';
    doc.words[_c] = 'A much longer last line';
    await tester.pump();
    expect(doc.selection.text, '第一段\nHello world\nA much longer last line');
    doc.words[_c] = '';
    await tester.pump();
    expect(doc.selection.text, '第一段\nHello world');
    TextResolver.instance = _Words()..[_c] = '🌍\n終わり';
    await tester.pump();
    expect(doc.selection.text, 'Alpha\nHello world\n🌍\n終わり');
    TextResolver.instance = null;
    await tester.pump();
    expect(doc.selection.text, 'Alpha\nHello world\nCharlie');
  });

  testDocument('无关译文、同帧回到原值和普通业务更新不走端点归零', (tester, doc) async {
    final source = ValueNotifier(_a);
    addTearDown(source.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: SelectionArea(
          controller: doc.selection,
          child: Column(
            children: [
              Div(key: const ValueKey(_a), style: _style, child: source),
              const Div(style: _style, child: _b),
            ],
          ),
        ),
      ),
    );
    await mouseDrag(tester, doc.point(_a, 1), doc.point(_a, 4));
    expect(doc.selection.text, 'lph');
    doc.words[_b] = '你好';
    doc.words[_a] = 'temporary';
    doc.words[_a] = _a;
    await tester.pump();
    expect(doc.selection.text, 'lph');
    doc.words['New'] = 'abc';
    source.value = 'New';
    await tester.pump();
    expect(doc.selection.text, 'bc', reason: '业务更新沿用原偏移并按当前显示长度裁剪');
  });

  testDocument('翻译与选区在同一帧提交：全选变长不沿用旧裁剪，局部选区折叠不闪现旧高亮', (tester, doc) async {
    await tester.pumpWidget(
      ElTestApp(
        home: SelectionArea(
          controller: doc.selection,
          child: const Div(
            key: ValueKey(_a),
            style: Style(fontSize: 20, lineHeight: 1, textBackgroundColor: Color(0xFFFEF08A)),
            child: _a,
          ),
        ),
      ),
    );
    final engine = tester.renderObject<RenderDiv>(doc.line(_a)).content as TextEngine;
    doc.selection.selectAll();
    await tester.pump();
    final full = engine.debugSelectionUnclippedOverlayCount;
    expect(full, greaterThan(0));
    doc.words[_a] = 'A longer label';
    await tester.pump();
    expect(engine.debugSelectionUnclippedOverlayCount, greaterThan(full));
    expect(engine.debugSelectionClipRectOverlayCount, 0);

    await mouseDrag(tester, doc.point(_a, 2), doc.point(_a, 6));
    expect(doc.selection.text, 'long');
    final partial = engine.debugSelectionClipRectOverlayCount;
    doc.words[_a] = 'Another longer label';
    await tester.pump();
    expect(doc.selection.hasSelection, isFalse);
    expect(engine.debugSelectionClipRectOverlayCount, partial);
  });

  testDocument('拖选中中段译文不打断鼠标；同一节点内两端重合时撤下手势，抬起不回写旧选区', (tester, doc) async {
    await doc.mount();
    final root = selectionRoots(tester).single;
    final mouse = await tester.startGesture(doc.point(_a, 2), kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(doc.point(_c, 3));
    await tester.pump();
    doc.words[_b] = 'Welcome';
    await tester.pump();
    expect(root.session.isPointerDragging, isTrue);
    expect(doc.selection.text, 'pha\nWelcome\nCha');
    await mouse.moveTo(doc.point(_a, 4));
    await tester.pump();
    expect(doc.selection.text, 'ph');
    doc.words[_a] = 'First';
    await tester.pump();
    expect(root.session.isPointerDragging, isFalse);
    expect(root.session.endpointsListenable.value, isNull);
    expect(doc.selection.hasSelection, isFalse);
    await mouse.up();
    await tester.pump();
    expect(doc.selection.hasSelection, isFalse);
  });

  testDocument('句柄拖动中整串替换让选区折叠，工具栏、句柄和放大镜一并收起', (tester, doc) async {
    await doc.mount();
    final root = selectionRoots(tester).single;
    await tester.longPressAt(doc.point(_b, 8));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(doc.selection.text, 'world');
    expect(find.byKey(probeToolbarKey), findsOneWidget);
    final handle = find.byKey(probeHandleKey(TextSelectionHandleType.right));
    final touch = await tester.startGesture(tester.getCenter(handle));
    addTearDown(touch.removePointer);
    await touch.moveBy(const Offset(-25, 0));
    await tester.pump();
    expect(root.session.isHandleDragInProgress, isTrue);
    doc.words[_b] = '你好世界';
    await tester.pumpAndSettle();
    expect(doc.selection.text, isNull);
    expect(root.session.endpointsListenable.value, isNull);
    expect(root.session.isHandleDragInProgress, isFalse);
    expect(root.session.dragInfoListenable.value, isNull);
    expect(find.byKey(probeToolbarKey), findsNothing);
    expect(handle, findsNothing);
    await touch.up();
    await tester.pump();
    expect(doc.selection.hasSelection, isFalse);
  });

  testDocument('回收后关闭解析器，离屏全选快照复制原文，重挂仍覆盖完整文字', (tester, doc) async {
    final clipboard = mockClipboard(tester);
    final scroll = GlobalKey<ScrollState>();
    doc.words['row-2'] = 'translated';
    await doc.mount(scroll: scroll);
    doc.selection.selectAll();
    await tester.pump();
    scroll.currentState!.jumpTo(600);
    await tester.pump();
    expect(doc.line('row-2'), findsNothing);
    expect(doc.selection.text, contains('translated'));
    TextResolver.instance = null;
    await tester.pump();
    await doc.selection.copy();
    expect(clipboard(), contains('row-1\nrow-2\nrow-3'));
    expect(clipboard(), isNot(contains('translated')));
    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(doc.range('row-2'), const TextRange(start: 0, end: 5));
  });

  testDocument('离屏更换语言：仅已回收的译文回退为原文，回挂按新语言显示且端点不越界', (tester, doc) async {
    final scroll = GlobalKey<ScrollState>();
    doc.words['row-2'] = 'station';
    doc.words['row-3'] = 'bridge';
    doc.words['row-4'] = 'street';
    await doc.mount(scroll: scroll);
    await mouseDrag(tester, doc.point('row-2', 3), doc.point('row-4', 3));
    expect(doc.selection.text, 'tion\nbridge\nstr');
    scroll.currentState!.jumpTo(600);
    await tester.pump();
    expect(doc.line('row-2'), findsNothing);
    final next = _Words()
      ..['row-2'] = '駅'
      ..['row-3'] = '橋'
      ..['row-4'] = '通り';
    TextResolver.instance = next;
    await tester.pump();
    expect(doc.selection.text, 'row-2\nrow-3\n');
    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(doc.selection.text, '駅\n橋\n');
    expect(doc.range('row-2'), const TextRange(start: 0, end: 1));
    expect(doc.range('row-4'), isNull);
  });

  testDocument('回收后更正同一策略的译文，回挂时不能将旧选区偏移套在新译文上', (tester, doc) async {
    final scroll = GlobalKey<ScrollState>();
    doc.words['row-2'] = 'translated';
    await doc.mount(scroll: scroll);
    await mouseDrag(tester, doc.point('row-2', 2), doc.point('row-2', 6));
    expect(doc.selection.text, 'ansl');
    scroll.currentState!.jumpTo(600);
    await tester.pump();
    expect(doc.line('row-2'), findsNothing);
    doc.words['row-2'] = 'correction';
    await tester.pump();
    expect(doc.selection.text, 'ansl', reason: '选中内容离屏后按快照复制，不继续订阅');
    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(doc.selection.text, isNull);
    expect(doc.range('row-2'), isNull);
  });
}
