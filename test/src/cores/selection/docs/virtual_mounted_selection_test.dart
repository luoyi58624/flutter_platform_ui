import 'package:base_ui/base_ui.dart' show ElScroll, ElSelectionController, ElDocsSelection, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/div/render/view.dart' show ElRenderView;
import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;

import '../support/el_test_app.dart';
import '../support/selection.dart' show selectionRoots;

Widget _host(Widget child) => ElTestApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: 200, child: child),
  ),
);

Set<String> _mountedLabels(WidgetTester tester) => tester
    .widgetList<ElView>(find.byType(ElView, skipOffstage: false))
    .map((view) => view.child)
    .whereType<String>()
    .where((text) => text.startsWith('row-'))
    .toSet();

Set<String> _selectedLabels(ElSelectionController selection) =>
    selection.text?.split('\n').where((text) => text.isNotEmpty).toSet() ?? {};

void main() {
  testWidgets('常驻列表全选包含已经挂载的离屏内容', (tester) async {
    final selection = ElSelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: selection,
          child: ElScroll(
            children: List.generate(20, (index) => ElView(style: ElStyle(height: 40), child: 'row-$index')),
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
      final selection = ElSelectionController();
      final scroll = ScrollController();
      addTearDown(selection.dispose);
      addTearDown(scroll.dispose);
      var builds = 0;
      await tester.pumpWidget(
        _host(
          ElDocsSelection(
            controller: selection,
            child: ElScroll.sliver(
              controller: scroll,
              scrollCacheExtent: .pixels(cache),
              slivers: [
                SliverList.builder(
                  itemCount: 120,
                  itemBuilder: (_, index) {
                    builds++;
                    return ElView(key: ValueKey(index), style: ElStyle(height: 40), child: 'row-$index');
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
    final selection = ElSelectionController();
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
        ElDocsSelection(
          controller: selection,
          child: ElScroll.sliver(
            controller: scroll,
            scrollCacheExtent: .pixels(0),
            slivers: [
              SliverList.builder(
                itemCount: 120,
                itemBuilder: (_, index) => Padding(
                  padding: EdgeInsets.zero,
                  child: ElView(key: ValueKey(index), style: ElStyle(height: 40), child: 'row-$index'),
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

  testWidgets('Flutter SliverList 自动滚动回收后，拖选只引用当前有效宿主', (tester) async {
    final selection = ElSelectionController();
    final scroll = ScrollController();
    addTearDown(selection.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: selection,
          child: ElScroll.sliver(
            controller: scroll,
            scrollCacheExtent: .pixels(0),
            slivers: [
              SliverList.builder(
                itemCount: 120,
                itemBuilder: (_, index) =>
                    ElView(key: ValueKey(index), style: ElStyle(height: 40), child: 'row-$index'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = _mountedLabels(tester);
    final first = tester.getRect(find.byKey(ValueKey(0)));
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.down(first.centerLeft + Offset(5, 0));
    await pointer.moveTo(Offset(80, 190));
    await tester.pump(Duration(milliseconds: 16));
    await pointer.moveTo(Offset(80, 240));
    for (var frame = 0; frame < 18; frame++) {
      await tester.pump(Duration(milliseconds: 16));
    }
    expect(scroll.offset, greaterThan(200));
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
    expect(
      selection.text,
      selected.map((participant) => participant.selectionTextForRange(participant.currentSelectionRange!)).join('\n'),
      reason: '复制文本必须完全来自当前挂载参与者的实际范围，不能保留已销毁条目',
    );
    for (final render in tester.allRenderObjects.whereType<ElRenderView>()) {
      final range = selectionParticipantOf(render)?.currentSelectionRange;
      if (range != null) {
        expect(range.end, lessThanOrEqualTo((selectionParticipantOf(render)?.selectionTextLength ?? 0)));
      }
    }
    expect(tester.takeException(), isNull);
  });
}
