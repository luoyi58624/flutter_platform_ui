import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show ViewportProbe;
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show TextSelectionHandleType;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart';

/// 虚拟滚动选区合同（计划第七节）：
///
/// - builder / recycler 条目按 (sliver, 序号) 保留身份：端点行滚出后保留，重挂按身份回绑并恢复样式；
///   选中行卸载前缓存文本，复制按文档序合并；从未渲染过的中间行不收集
/// - Ctrl+A 先选视口内可见条目，滚动后继续收集新可见条目，已选条目离屏后保留文本和范围
/// - recycler 换绑与 notifyItemsInserted 后高亮跟随内容而不是槽位
///
/// 每行字号 20、行高 1，行高 20px；视口 400×200，一屏 10 行。

const _style = Style(fontSize: 20, lineHeight: 1);

Widget _app(Widget child, {SelectionStyle? selectionStyle}) => ElTestApp(
  selectionStyle: selectionStyle,
  home: Directionality(
    textDirection: TextDirection.ltr,
    child: Div(
      style: Style(alignment: Alignment.topLeft),
      child: child,
    ),
  ),
);

Widget _row(int i) => Div(key: ValueKey('row-$i'), style: _style, child: 'row-$i');

Finder _rowF(int i, {bool skipOffstage = true}) => find.byKey(ValueKey('row-$i'), skipOffstage: skipOffstage);

Finder _label(String text, {bool skipOffstage = true}) =>
    find.byWidgetPredicate((widget) => widget is Div && widget.child == text, skipOffstage: skipOffstage);

String _rows(Iterable<int> ids) => ids.map((i) => 'row-$i').join('\n');

Iterable<int> _range(int from, int to) sync* {
  for (var i = from; i <= to; i++) {
    yield i;
  }
}

Widget _document({
  required SelectionController controller,
  required List<Widget> segments,
  GlobalKey<ScrollState>? scroll,
  double? belt,
  ValueChanged<String?>? onChanged,
  SelectionStyle? selectionStyle,
}) {
  final root = SelectionArea(
    verticalAutoScrollBeltExtent: belt,

    controller: controller,
    onSelectionChanged: onChanged,
    child: Scroll(key: scroll, children: segments),
  );
  return _app(
    Div(style: const .new(width: 400, height: 200), child: root),
    selectionStyle: selectionStyle,
  );
}

Widget _builderList([int count = 100, double cache = 0]) =>
    VirtualList.builder(scrollCacheExtent: .pixels(cache), itemCount: count, itemBuilder: (_, i) => _row(i));

/// 鼠标在 [from] 按下后移到视口下方，逐帧推进自动滚动直到 [until] 成立；返回仍按住的手势。
Future<TestGesture> _autoScrollDown(WidgetTester tester, Offset from, bool Function() until) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(from + const Offset(0, 40));
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(const Offset(100, 230));
  for (var frame = 0; frame < 1500 && !until(); frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(until(), isTrue, reason: '自动滚动应推进到目标位置');
  return gesture;
}

Future<void> _release(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.removePointer();
  await tester.pump(kSelectionClickGap);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('builder 列表从第 2 项拖到第 40 项（经自动滚动）：复制包含 2..40 全部且顺序正确', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_document(controller: controller, scroll: scroll, segments: [_builderList()]));

    final gesture = await _autoScrollDown(
      tester,
      textStart(tester, _rowF(2)),
      () => scroll.currentState!.offset >= 700,
    );
    expect(_rowF(2, skipOffstage: false), findsNothing, reason: '起点行已经卸载');
    // 指针回到视口中部停止自动滚动，再把第 40 项摆到视口中部，落在它的末尾。
    await gesture.moveTo(const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 16));
    scroll.currentState!.jumpTo(700);
    await tester.pump();
    await gesture.moveTo(caretPoint(tester, _rowF(40), 6, after: true));
    await tester.pump(const Duration(milliseconds: 16));
    await _release(tester, gesture);

    final expected = _rows(_range(2, 40));
    expect(controller.text, expected);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), expected);
  });

  testWidgets('拖完滚回顶部：第 2 项起点样式恢复，句柄位置正确', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _document(controller: controller, scroll: scroll, segments: [_builderList()], selectionStyle: probe),
    );
    final left = find.byKey(probeHandleKey(TextSelectionHandleType.left));
    final right = find.byKey(probeHandleKey(TextSelectionHandleType.right));

    final hold = await tester.startGesture(glyphCenter(tester, _rowF(2), 1));
    await tester.pump(const Duration(milliseconds: 500));
    await hold.up();
    await _settle(tester);
    expect(controller.text, 'row');
    expect(isPainted(tester, left), isTrue);
    final anchorDelta = tester.getRect(left).topLeft - tester.getRect(_rowF(2)).topLeft;

    // 终点句柄拖到视口底边触发自动滚动，起点行随之卸载。
    final end = tester.getCenter(right);
    final drag = await tester.startGesture(end);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 1; i <= 8; i++) {
      await drag.moveTo(Offset.lerp(end, Offset(end.dx, 195), i / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var frame = 0; frame < 1500 && scroll.currentState!.offset < 400; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.currentState!.offset, greaterThanOrEqualTo(400));
    await drag.moveTo(Offset(end.dx, 100));
    await tester.pump(const Duration(milliseconds: 16));
    await drag.up();
    await _settle(tester);
    expect(_rowF(2, skipOffstage: false), findsNothing);
    final selected = controller.text;
    expect(selected, startsWith('row-2\nrow-3\n'));

    scroll.currentState!.jumpTo(0);
    await _settle(tester);
    expect(participantRange(tester, _rowF(2)), const TextRange(start: 0, end: 5), reason: '重挂后按身份回绑高亮');
    expect(participantRange(tester, _rowF(1)), isNull);
    expect(controller.text, selected);
    expect(isPainted(tester, left), isTrue);
    final restored = tester.getRect(left).topLeft - tester.getRect(_rowF(2)).topLeft;
    expect(restored.dx, closeTo(anchorDelta.dx, 0.5), reason: '起点句柄回到第 2 项起点');
    expect(restored.dy, closeTo(anchorDelta.dy, 0.5));
  });

  testWidgets('起点行卸载后 Shift+点击扩展：起点不丢', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_document(controller: controller, scroll: scroll, segments: [_builderList()]));

    await mouseDrag(tester, caretPoint(tester, _rowF(1), 1), caretPoint(tester, _rowF(3), 3));
    expect(controller.text, 'ow-1\nrow-2\nrow');
    for (var offset = 20.0; offset <= 60; offset += 20) {
      scroll.currentState!.jumpTo(offset);
      await tester.pump();
    }
    expect(_rowF(1, skipOffstage: false), findsNothing, reason: 'anchor 所在行已卸载');

    await mouseClick(tester, caretPoint(tester, _rowF(11), 3), shift: true);
    expect(controller.text, ['ow-1', ..._range(2, 10).map((i) => 'row-$i'), 'row'].join('\n'));

    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(participantRange(tester, _rowF(1)), const TextRange(start: 1, end: 5));
    expect(participantRange(tester, _rowF(0)), isNull);
  });

  testWidgets('recycler：选中第 5 项后滚动，槽位复用给后面的条目时无高亮；滚回后第 5 项高亮恢复', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    final labels = [for (var i = 0; i < 100; i++) 'row-$i'];
    await tester.pumpWidget(
      _document(
        controller: controller,
        scroll: scroll,
        segments: [
          VirtualList.recycler(
            scrollCacheExtent: const .pixels(0),
            itemCount: labels.length,
            itemBuilder: (context, index) => ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, value, _) => Div(style: _style, child: labels[value]),
            ),
          ),
        ],
      ),
    );

    await mouseDrag(
      tester,
      caretPoint(tester, _label('row-5'), 0),
      caretPoint(tester, _label('row-5'), 5, after: true),
    );
    expect(controller.text, 'row-5');

    scroll.currentState!.jumpTo(500);
    await tester.pump();
    expect(_label('row-5', skipOffstage: false), findsNothing);
    for (var i = 25; i < 35; i++) {
      expect(participantRange(tester, _label('row-$i')), isNull, reason: '复用槽位后的 row-$i 不应带着旧高亮');
    }
    expect(controller.text, 'row-5', reason: '滚出后复制仍包含已选内容');

    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(participantRange(tester, _label('row-5')), const TextRange(start: 0, end: 5));
    for (var i = 0; i < 10; i++) {
      if (i == 5) continue;
      expect(participantRange(tester, _label('row-$i')), isNull, reason: 'row-$i');
    }
  });

  testWidgets('recycler 插入及删除条目时，离屏选区跟随原内容', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    final labels = [for (var i = 0; i < 50; i++) 'item-$i'];
    late StateSetter rebuild;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return _document(
            controller: controller,
            scroll: scroll,
            segments: [
              VirtualList.recycler(
                scrollCacheExtent: const .pixels(200),
                itemCount: labels.length,
                itemBuilder: (context, index) => ValueListenableBuilder<int>(
                  valueListenable: index,
                  builder: (context, value, _) => Div(style: _style, child: labels[value]),
                ),
              ),
            ],
          );
        },
      ),
    );

    await mouseDrag(
      tester,
      caretPoint(tester, _label('item-3'), 0),
      caretPoint(tester, _label('item-3'), 6, after: true),
    );
    expect(controller.text, 'item-3');

    scroll.currentState!.notifyItemsInserted(0, 3);
    rebuild(() => labels.insertAll(0, ['new-0', 'new-1', 'new-2']));
    await tester.pump();
    await tester.pump();

    expect(controller.text, 'item-3');
    expect(participantRange(tester, _label('item-3', skipOffstage: false)), const TextRange(start: 0, end: 6));
    final mounted = tester
        .widgetList<Div>(find.byType(Div, skipOffstage: false))
        .map((view) => view.child)
        .whereType<String>()
        .where((text) => text.startsWith('item-') || text.startsWith('new-'))
        .toSet();
    expect(mounted, contains('item-0'), reason: '原序号 3 的槽位现在显示 item-0');
    for (final text in mounted.difference({'item-3'})) {
      expect(participantRange(tester, _label(text, skipOffstage: false)), isNull, reason: '$text 不应被高亮');
    }

    scroll.currentState!.jumpTo(600);
    await tester.pumpAndSettle();
    scroll.currentState!.notifyItemsRemoved(0, 3);
    rebuild(() => labels.removeRange(0, 3));
    await tester.pumpAndSettle();
    expect(controller.text, 'item-3', reason: '已离屏的选区也应平移到原记录的新序号');

    scroll.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    expect(participantRange(tester, _label('item-3')), const TextRange(start: 0, end: 6));
    scroll.currentState!.notifyItemsRemoved(3, 1);
    rebuild(() => labels.removeAt(3));
    await tester.pumpAndSettle();
    expect(controller.text, isNull);
    expect(participantRange(tester, _label('item-4')), isNull, reason: '删除已选条目后相同序号不能继承高亮');
  });

  testWidgets('Ctrl+A 只选视口内可见条目，缓存区条目不选；复制 = 可见条目文本', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_document(controller: controller, segments: [_builderList(100, 200)]));
    expect(_rowF(12, skipOffstage: false), findsOneWidget, reason: '缓存区条目已挂载');

    await mouseClick(tester, glyphCenter(tester, _rowF(1), 1));
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    final visible = _rows(_range(0, 9));
    expect(controller.text, visible);
    expect(participantRange(tester, _rowF(9)), const TextRange(start: 0, end: 5));
    expect(participantRange(tester, _rowF(10, skipOffstage: false)), isNull);
    expect(participantRange(tester, _rowF(12, skipOffstage: false)), isNull);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), visible);
  });

  testWidgets('Ctrl+A 后多次远跳，只累积实际进入视口的条目，离屏后仍可复制并恢复高亮', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_document(controller: controller, scroll: scroll, segments: [_builderList(100, 200)]));
    await mouseClick(tester, glyphCenter(tester, _rowF(1), 1));
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(controller.text, _rows(_range(0, 9)));

    scroll.currentState!.jumpTo(400);
    await tester.pump();
    expect(_rowF(0, skipOffstage: false), findsNothing, reason: '已选条目滚出后卸载');
    for (final i in [..._range(10, 19), ..._range(30, 39)]) {
      expect(participantRange(tester, _rowF(i, skipOffstage: false)), isNull, reason: '缓存中的 row-$i 尚未显示');
    }
    for (final i in _range(20, 29)) {
      expect(participantRange(tester, _rowF(i)), const TextRange(start: 0, end: 6));
    }
    expect(controller.text, _rows([..._range(0, 9), ..._range(20, 29)]));

    scroll.currentState!.jumpTo(800);
    await tester.pump();
    expect(_rowF(20, skipOffstage: false), findsNothing, reason: '后续加入的条目也已经卸载');
    final expected = _rows([..._range(0, 9), ..._range(20, 29), ..._range(40, 49)]);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), expected);

    scroll.currentState!.jumpTo(400);
    await tester.pump();
    expect(participantRange(tester, _rowF(20)), const TextRange(start: 0, end: 6));
    expect(participantRange(tester, _rowF(19, skipOffstage: false)), isNull);

    scroll.currentState!.jumpTo(0);
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      expect(participantRange(tester, _rowF(i)), TextRange(start: 0, end: 'row-$i'.length), reason: 'row-$i 样式恢复');
    }
    expect(participantRange(tester, _rowF(10, skipOffstage: false)), isNull);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), expected);

    final registry = selectionRoots(tester).single.registry;
    final gone = registry.entries.firstWhere((member) => member.index == 20);
    expect(gone.snapshot, isNotNull);
    await pressCommand(tester, LogicalKeyboardKey.keyA);
    expect(controller.text, _rows(_range(0, 9)), reason: '再按一次全选会根据当前视口重新开始');
    expect(gone.snapshot, isNull);
    expect(registry.orderOf(gone), -1);
  });

  testWidgets('缓存窗口覆盖整个列表时，条目无需重挂便可随视口加入全选', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_document(controller: controller, scroll: scroll, segments: [_builderList(30, 1000)]));
    final cached = _rowF(10);
    final initiallyMounted = tester.renderObject(cached);

    var layouts = 0;
    ViewportProbe.onVisit = (phase) {
      if (phase == 'layout') layouts++;
    };
    addTearDown(() => ViewportProbe.onVisit = null);
    scroll.currentState!.jumpTo(2);
    await tester.pump();
    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(layouts, 0, reason: '尚未选中文字时，缓存内平移不应触发段布局');

    controller.selectAll();
    expect(controller.text, _rows(_range(0, 9)));
    expect(participantRange(tester, cached), isNull);

    scroll.currentState!.jumpTo(1);
    await tester.pumpAndSettle();
    expect(tester.renderObject(cached), same(initiallyMounted));
    expect(controller.text, _rows(_range(0, 10)), reason: '只露出一像素也算实际进入视口');
    expect(participantRange(tester, cached), const TextRange(start: 0, end: 6));

    controller.clear();
    scroll.currentState!.jumpTo(400);
    await tester.pumpAndSettle();
    expect(controller.text, isNull, reason: '清除后停止吸收新可见条目');
  });

  testWidgets('内层虚拟视口起初完全离屏，外层滚动露出后也加入全选', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(width: 400, height: 200),
          child: SelectionArea(
            controller: controller,
            child: Scroll(
              key: scroll,
              children: [
                const Div(style: Style(width: 400, height: 500)),
                Div(
                  style: Style(width: 400, height: 100),
                  child: Scroll(children: [_builderList(100, 250)]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final initial = tester.renderObject(_rowF(0, skipOffstage: false));
    controller.selectAll();
    expect(controller.text, isNull);
    scroll.currentState!.jumpTo(400);
    await tester.pumpAndSettle();
    expect(tester.renderObject(_rowF(0)), same(initial));
    expect(controller.text, _rows(_range(0, 4)));
    expect(participantRange(tester, _rowF(5, skipOffstage: false)), isNull);
  });

  testWidgets('分隔列表按文档序保留实际可见的条目和分隔内容', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _document(
        controller: controller,
        scroll: scroll,
        segments: [
          VirtualList.separated(
            scrollCacheExtent: const .pixels(200),
            itemCount: 100,
            itemBuilder: (_, i) => _row(i),
            separatorBuilder: (_, i) => Div(style: _style, child: 'separator-$i'),
          ),
        ],
      ),
    );

    Iterable<String> text(int start, int end) sync* {
      for (var i = start; i <= end; i++) {
        yield 'row-$i';
        yield 'separator-$i';
      }
    }

    controller.selectAll();
    expect(controller.text, text(0, 4).join('\n'));
    scroll.currentState!.jumpTo(600);
    await tester.pumpAndSettle();
    expect(controller.text, [...text(0, 4), ...text(15, 19)].join('\n'));
    expect(participantRange(tester, _label('separator-14', skipOffstage: false)), isNull);
    expect(participantRange(tester, _label('separator-15')), const TextRange(start: 0, end: 12));
  });

  for (final recycler in [false, true]) {
    for (final masonry in [false, true]) {
      testWidgets('网格/瀑布流全选按条目序收集同一视口 masonry=$masonry recycler=$recycler', (tester) async {
        final controller = SelectionController();
        final scroll = GlobalKey<ScrollState>();
        addTearDown(controller.dispose);
        final items = <int>{};
        Widget tile(int i) => TestBox(height: 20.0 + i % 3 * 10, child: _row(i));
        Widget reusableTile(BuildContext context, ValueListenable<int> index) =>
            ValueListenableBuilder<int>(valueListenable: index, builder: (_, i, _) => tile(i));
        final sliver = switch ((masonry, recycler)) {
          (false, false) => VirtualGrid.builder(
            scrollCacheExtent: const .pixels(100),
            itemCount: 100,
            crossAxisCount: 2,
            mainAxisExtent: 40,
            itemBuilder: (_, i) => tile(i),
          ),
          (false, true) => VirtualGrid.recycler(
            scrollCacheExtent: const .pixels(100),
            itemCount: 100,
            crossAxisCount: 2,
            mainAxisExtent: 40,
            itemBuilder: reusableTile,
          ),
          (true, false) => VirtualMasonry.builder(
            scrollCacheExtent: const .pixels(100),
            itemCount: 100,
            crossAxisCount: 2,
            itemBuilder: (_, i) => tile(i),
          ),
          (true, true) => VirtualMasonry.recycler(
            scrollCacheExtent: const .pixels(100),
            itemCount: 100,
            crossAxisCount: 2,
            itemBuilder: reusableTile,
          ),
        };
        await tester.pumpWidget(_document(controller: controller, scroll: scroll, segments: [sliver]));

        Set<int> visible() {
          const viewport = Rect.fromLTWH(0, 0, 400, 200);
          return {
            for (var i = 0; i < 100; i++)
              if (_rowF(i).evaluate().isNotEmpty && viewport.overlaps(tester.getRect(_rowF(i)))) i,
          };
        }

        items.addAll(visible());
        expect(items, isNotEmpty);
        final initial = items.toSet();
        controller.selectAll();
        expect(controller.text, _rows(items.toList()..sort()));
        scroll.currentState!.jumpTo(800);
        await tester.pumpAndSettle();
        final next = visible();
        expect(next, isNotEmpty);
        expect(next.intersection(initial), isEmpty);
        items.addAll(next);
        expect(controller.text, _rows(items.toList()..sort()));
        scroll.currentState!.jumpTo(0);
        await tester.pumpAndSettle();
        for (final i in initial) {
          expect(participantRange(tester, _rowF(i)), TextRange(start: 0, end: 'row-$i'.length));
        }
        expect(controller.text, _rows(items.toList()..sort()));
      });
    }
  }

  testWidgets('[正文 A, 虚拟列表, 正文 B] 跨三者选中：复制顺序 A → 列表 → B', (tester) async {
    const a = Key('text-a');
    const b = Key('text-b');
    final clipboard = mockClipboard(tester);
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _document(
        controller: controller,
        scroll: scroll,
        segments: [
          const SizedBox(
            child: Div(key: a, style: _style, child: 'text A'),
          ),
          _builderList(20),
          const SizedBox(
            child: Div(key: b, style: _style, child: 'text B'),
          ),
        ],
      ),
    );

    final gesture = await _autoScrollDown(
      tester,
      textStart(tester, find.byKey(a)),
      () => scroll.currentState!.offset >= scroll.currentState!.maxScrollExtent,
    );
    await gesture.moveTo(caretPoint(tester, find.byKey(b), 6, after: true));
    await tester.pump(const Duration(milliseconds: 16));
    await _release(tester, gesture);
    expect(_rowF(0, skipOffstage: false), findsNothing, reason: '列表前段已卸载，靠缓存参与复制');

    final expected = ['text A', ..._range(0, 19).map((i) => 'row-$i'), 'text B'].join('\n');
    expect(controller.text, expected);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), expected);
  });

  testWidgets('远跳（等价于拖动滚动条）后 Shift+点击：未渲染过的中间行不进入复制，两端端点正确', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    // 感应带设为 0，拖到最后一行时不触发自动滚动。
    await tester.pumpWidget(_document(controller: controller, scroll: scroll, belt: 0, segments: [_builderList()]));

    await mouseDrag(tester, caretPoint(tester, _rowF(1), 2), caretPoint(tester, _rowF(9), 5, after: true));
    expect(controller.text, ['w-1', ..._range(2, 9).map((i) => 'row-$i')].join('\n'));
    expect(scroll.currentState!.offset, 0);

    scroll.currentState!.jumpTo(1500);
    await tester.pump();
    await mouseClick(tester, caretPoint(tester, _rowF(77), 3), shift: true);
    final expected = ['w-1', ..._range(2, 9).map((i) => 'row-$i'), 'row-75', 'row-76', 'row'].join('\n');
    expect(controller.text, expected, reason: '第 10..74 项从未渲染过，不进入复制');
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), expected);
    expect(participantRange(tester, _rowF(77)), const TextRange(start: 0, end: 3));

    scroll.currentState!.jumpTo(0);
    await tester.pump();
    expect(participantRange(tester, _rowF(1)), const TextRange(start: 2, end: 5));
    expect(participantRange(tester, _rowF(0)), isNull);
  });

  testWidgets('拖动中参与者集合变化的过渡帧不发出空选区通知', (tester) async {
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    final callbacks = <String?>[];
    final notified = <String?>[];
    controller.addListener(() => notified.add(controller.text));
    await tester.pumpWidget(
      _document(controller: controller, scroll: scroll, onChanged: callbacks.add, segments: [_builderList()]),
    );

    final gesture = await _autoScrollDown(
      tester,
      textStart(tester, _rowF(2)),
      () => scroll.currentState!.offset >= 600,
    );
    await gesture.moveTo(const Offset(100, 100));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _release(tester, gesture);

    for (final (name, events) in [('onSelectionChanged', callbacks), ('controller 通知', notified)]) {
      final first = events.indexWhere((text) => text != null && text.isNotEmpty);
      expect(first, isNonNegative, reason: '$name 至少报告过一次选区');
      final empty = events.skip(first).where((text) => text == null || text.isEmpty).toList();
      expect(empty, isEmpty, reason: '$name 在拖动中途报告了空选区：$events');
    }
    expect(controller.hasSelection, isTrue);
  });
}
