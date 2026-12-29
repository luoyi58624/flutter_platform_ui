import 'package:flutter/widgets.dart' show CustomScrollView;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart' show selectionRoots;

Widget _host(Widget child) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: Div(style: Style(width: 400, height: 200), child: child),
  ),
);

Set<String> _mountedLabels(WidgetTester tester) => tester
    .widgetList<Div>(find.byType(Div, skipOffstage: false))
    .map((view) => view.child)
    .whereType<String>()
    .where((text) => text.startsWith('row-'))
    .toSet();

Set<String> _selectedLabels(SelectionController selection) =>
    selection.text?.split('\n').where((text) => text.isNotEmpty).toSet() ?? {};

void main() {
  testWidgets('常驻列表全选包含已经挂载的离屏内容', (tester) async {
    final selection = SelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: selection,
          child: Scroll(
            children: .generate(20, (index) => Div(style: .new(height: 40), child: 'row-$index')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    selection.selectAll();
    expect(_selectedLabels(selection), {for (var index = 0; index < 20; index++) 'row-$index'});
  });

  for (final cache in [0.0, 400.0]) {
    testWidgets('Flutter SliverList cache=$cache：全选不构建或保活其他条目', (tester) async {
      final selection = SelectionController();
      final scroll = ScrollController();
      addTearDown(selection.dispose);
      addTearDown(scroll.dispose);
      var builds = 0;
      await tester.pumpWidget(
        _host(
          DocsSelection(
            controller: selection,
            child: CustomScrollView(
              controller: scroll,
              scrollCacheExtent: .pixels(cache),
              slivers: [
                MountedSliver(
                  itemCount: 120,
                  itemBuilder: (_, index) {
                    builds++;
                    return Div(key: ValueKey(index), style: Style(height: 40), child: 'row-$index');
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initial = _mountedLabels(tester);
      final before = builds;
      selection.selectAll();
      await tester.pump();
      expect(_selectedLabels(selection), initial);
      expect(builds, before);

      scroll.jumpTo(2400);
      await tester.pumpAndSettle();
      final current = _mountedLabels(tester);
      expect(initial.difference(current), isNotEmpty, reason: '离屏旧窗口确实发生回收');
      expect(_selectedLabels(selection), initial.intersection(current), reason: '只保留仍挂载的原选中项');
      selection.selectAll();
      await tester.pump();
      expect(_selectedLabels(selection), current);

      // 固定尺寸列表可能正常保留测量样本；对照未选中滚动，证明没有额外的选区保活。
      selection.clear();
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      scroll.jumpTo(2400);
      await tester.pumpAndSettle();
      expect(_mountedLabels(tester), current);
    });
  }

  testWidgets('Flutter SliverList 复制不补齐已销毁行', (tester) async {
    final selection = SelectionController();
    final scroll = ScrollController();
    addTearDown(selection.dispose);
    addTearDown(scroll.dispose);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: selection,
          child: CustomScrollView(
            controller: scroll,
            scrollCacheExtent: .pixels(0),
            slivers: [
              MountedSliver(
                itemCount: 120,
                itemBuilder: (_, index) => Div(
                  style: Style(padding: EdgeInsets.zero),
                  child: Div(key: ValueKey(index), style: Style(height: 40), child: 'row-$index'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = _mountedLabels(tester);
    selection.selectAll();
    await tester.pump();
    scroll.jumpTo(2400);
    await tester.pumpAndSettle();
    selection.selectAll();
    await tester.pump();
    await selection.copy();
    expect(copied?.split('\n').toSet(), _mountedLabels(tester));
    final destroyed = initial.difference(_mountedLabels(tester));
    expect(destroyed, isNotEmpty);
    expect(copied!.split('\n').toSet().intersection(destroyed), isEmpty);
  });

  for (final indexed in [false, true]) {
    testWidgets('自动滚动回收后，拖选只引用当前宿主，按序号保存经过的内容 indexed=$indexed', (tester) async {
      final selection = SelectionController();
      final scroll = GlobalKey<ScrollState>();
      addTearDown(selection.dispose);
      await tester.pumpWidget(
        _host(
          DocsSelection(
            controller: selection,
            child: !indexed
                ? Scroll(
                    key: scroll,
                    children: [
                      Builder(
                        builder: (ctx) => AnimatedBuilder(
                          animation: Scroll.of(ctx).offsetListenable,
                          builder: (context, _) {
                            // 没有序号协议的普通内容：只挂载与窗口相交的行，离屏后不可复制。
                            final first = scroll.currentState != null
                                ? (scroll.currentState!.offset / 40).floor().clamp(0, 115)
                                : 0;
                            final end = (first + 6).clamp(0, 120);
                            return Column(
                              mainAxisSize: .min,
                              crossAxisAlignment: .stretch,
                              children: [
                                SizedBox(height: 40.0 * first),
                                for (var index = first; index < end; index++)
                                  Div(key: ValueKey(index), style: .new(height: 40), child: 'row-$index'),
                                SizedBox(height: 40.0 * (120 - end)),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  )
                : Scroll(
                    key: scroll,
                    children: [
                      VirtualList.builder(
                        scrollCacheExtent: const .pixels(0),
                        itemCount: 120,
                        itemBuilder: (_, index) =>
                            Div(key: ValueKey(index), style: Style(height: 40), child: 'row-$index'),
                      ),
                    ],
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initial = _mountedLabels(tester);
      final first = selectionRoots(tester).single.registry.ordered.first;
      final caret = first.selectionCaretGeometryAt(0)!;
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.down(first.box.localToGlobal(caret.position + Offset(1, caret.lineHeight / 2)));
      await pointer.moveTo(Offset(80, 190));
      await tester.pump(Duration(milliseconds: 16));
      await pointer.moveTo(Offset(80, 240));
      for (var frame = 0; frame < 18; frame++) {
        await tester.pump(Duration(milliseconds: 16));
      }
      expect(scroll.currentState!.offset, greaterThan(200));
      expect(initial.difference(_mountedLabels(tester)), isNotEmpty);
      await pointer.moveTo(Offset(90, 150));
      await tester.pump();
      await pointer.up();
      await pointer.removePointer();
      await tester.pumpAndSettle();
      final live = _mountedLabels(tester);
      expect(_selectedLabels(selection), isNotEmpty, reason: '旧节点回收后仍能选择当前有效范围');
      // 首尾行可以只选一部分文字，不能把片段（例如 row-9 中的 "9"）当成整行标签。
      final selected = selectionRoots(tester).single.registry.ordered
          .where((participant) => participant.currentSelectionRange != null);
      expect(
        selected
            .map(
              (participant) =>
                  participant.selectionTextForRange(TextRange(start: 0, end: participant.selectionTextLength)),
            )
            .toSet()
            .difference(live),
        isEmpty,
      );
      final visibleText = selected
          .map((participant) => participant.selectionTextForRange(participant.currentSelectionRange!))
          .join('\n');
      if (indexed) {
        // 按序号保存经过的内容，不持有已回收节点，也不能丢失起点或中间行。
        final lines = selection.text!.split('\n');
        expect(lines.length, greaterThan(live.length));
        expect(lines.first, endsWith('0'));
        for (var i = 1; i < lines.length - 1; i++) {
          expect(lines[i], 'row-$i');
        }
        expect(selection.text, endsWith(visibleText));
      } else {
        expect(selection.text, visibleText, reason: '没有序号映射时不保留已销毁条目');
      }
      for (final render in tester.allRenderObjects.whereType<RenderDiv>()) {
        final range = selectionParticipantOf(render)?.currentSelectionRange;
        if (range != null) {
          expect(range.end, lessThanOrEqualTo((selectionParticipantOf(render)?.selectionTextLength ?? 0)));
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
