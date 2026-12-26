import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';
import '../cores/div/support/semantics.dart';

const _size = Size(300, 200);

Widget _page(int index, List<int> taps) => Div(
  key: ValueKey('page-$index'),
  semantics: Semantics(container: true, explicitChildNodes: true, label: 'page-$index'),
  style: Style(alignment: .center),
  child: Div(
    key: ValueKey('button-$index'),
    semantics: Semantics(container: true, mergeDescendants: true, button: true, onTap: () => taps.add(index)),
    style: Style(width: 80, height: 40),
    child: 'button-$index',
  ),
);

Widget _host(PageController controller, List<int> taps, {Axis axis = .horizontal, ValueChanged<int>? onChanged}) =>
    Directionality(
      textDirection: .ltr,
      child: ScrollConfiguration(
        behavior: ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
        child: PageView(
          // 允许辅助技术跨页定位，并缓存邻页以核对滚动中的语义几何。
          allowImplicitScrolling: true,
          controller: controller,
          scrollDirection: axis,
          onPageChanged: onChanged,
          children: [for (var i = 0; i < 3; i++) _page(i, taps)],
        ),
      ),
    );

SemanticsNode _scrollNode(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.getSemanticsData().scrollPosition != null) nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.binding.renderViews.single.debugSemantics!);
  expect(nodes, hasLength(1));
  return nodes.single;
}

/// 当前页及其按钮的几何、两种命中都落在当前页，离屏页不在视口内暴露可命中区域。
void _expectCurrent(WidgetTester tester, ElSemanticsTestBinding binding, int current) {
  final ratio = tester.view.devicePixelRatio;
  binding.expectGeometry(tester, find.byKey(ValueKey('page-$current')));
  binding.expectGeometry(tester, find.byKey(ValueKey('button-$current')));
  final button = tester.getRect(find.byKey(ValueKey('button-$current'))).center * ratio;
  expect(binding.hitTestSemantics(button)?.label, 'button-$current');
  expect(binding.hitTestWindowsSemantics(button)?.label, 'button-$current');
  final blank = (tester.getRect(find.byKey(ValueKey('page-$current'))).topLeft + Offset(6, 6)) * ratio;
  expect(binding.hitTestSemantics(blank)?.label, 'page-$current');
  expect(binding.hitTestWindowsSemantics(blank)?.label, 'page-$current');
  final screen = physicalSemanticsRect(tester, Offset.zero & _size);
  for (final node in binding.reachableNodes) {
    if (!node.label.startsWith('page-') && !node.label.startsWith('button-')) continue;
    if (node.label.endsWith('-$current')) continue;
    final visible = binding.submittedRect(node.id).intersect(screen);
    expect(visible.width > .5 && visible.height > .5, isFalse, reason: '离屏页 ${node.label} 不能在视口内占位');
  }
}

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  for (final ratio in [1.0, 1.75]) {
    for (final axis in Axis.values) {
      testWidgets('语义翻页动作切换当前页并同步坐标 axis=${axis.name} dpr=$ratio', (tester) async {
        tester.view.devicePixelRatio = ratio;
        tester.view.physicalSize = _size * ratio;
        addTearDown(tester.view.reset);
        final controller = PageController();
        addTearDown(controller.dispose);
        final taps = <int>[];
        final changes = <int>[];
        await tester.pumpWidget(_host(controller, taps, axis: axis, onChanged: changes.add));
        final next = axis == Axis.horizontal ? SemanticsAction.scrollLeft : SemanticsAction.scrollUp;
        final previous = axis == Axis.horizontal ? SemanticsAction.scrollRight : SemanticsAction.scrollDown;
        final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
        _expectCurrent(tester, binding, 0);

        var data = _scrollNode(tester).getSemanticsData();
        expect(data.hasAction(next), isTrue, reason: '首页应能用读屏翻到下一页');
        expect(data.hasAction(previous), isFalse);
        owner.performAction(_scrollNode(tester).id, next);
        await tester.pumpAndSettle();
        expect(controller.page, 1);
        expect(changes, [1]);
        _expectCurrent(tester, binding, 1);
        data = _scrollNode(tester).getSemanticsData();
        expect(data.hasAction(next), isTrue);
        expect(data.hasAction(previous), isTrue);

        owner.performAction(tester.getSemantics(find.byKey(ValueKey('button-1'))).id, SemanticsAction.tap);
        expect(taps, [1]);

        owner.performAction(_scrollNode(tester).id, previous);
        await tester.pumpAndSettle();
        expect(controller.page, 0);
        _expectCurrent(tester, binding, 0);
      });

      testWidgets('程序翻页动画逐帧与结束后坐标同步 axis=${axis.name} dpr=$ratio', (tester) async {
        tester.view.devicePixelRatio = ratio;
        tester.view.physicalSize = _size * ratio;
        addTearDown(tester.view.reset);
        final controller = PageController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller, [], axis: axis));
        // 官方分页只挂载当前页及缓存邻页，目标页在动画进入缓存范围后才出现。
        expect(find.byKey(ValueKey('page-2')), findsNothing);
        unawaited(controller.animateToPage(2, duration: Duration(milliseconds: 200), curve: Curves.linear));
        await tester.pump();
        for (var frame = 0; frame < 4; frame++) {
          await tester.pump(Duration(milliseconds: 40));
          final finder = find.byKey(ValueKey('page-1'));
          final visible = tester.getRect(finder).intersect(Offset.zero & _size);
          if (visible.width > 0 && visible.height > 0) {
            expectSemanticsRect(
              binding.submittedRect(tester.getSemantics(finder).id),
              // 官方滚动保留节点的完整矩形，通过祖先裁剪限定语义命中。
              physicalSemanticsRect(tester, tester.getRect(finder)),
            );
          }
        }
        await tester.pumpAndSettle();
        expect(controller.page, 2);
        final pageId = tester.getSemantics(find.byKey(ValueKey('page-2'))).id;
        _expectCurrent(tester, binding, 2);
        await reassembleSemantics(tester);
        expect(tester.getSemantics(find.byKey(ValueKey('page-2'))).id, pageId, reason: '重组应保留已挂载页面的语义节点');
        _expectCurrent(tester, binding, 2);
      });
    }
  }

  testWidgets('翻页后才开启语义、重建与卸载恢复', semanticsEnabled: false, (tester) async {
    tester.view.devicePixelRatio = 1.75;
    tester.view.physicalSize = _size * 1.75;
    addTearDown(tester.view.reset);
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller, []));
    controller.jumpToPage(1);
    await tester.pump();
    // 上一用例的清理帧也可能提交更新；这里检查当前语义开关，而非历史批次数。
    expect(tester.binding.semanticsEnabled, isFalse);
    final handle = tester.ensureSemantics();
    try {
      await tester.pump();
      _expectCurrent(tester, binding, 1);
      await tester.pumpWidget(_host(controller, [], onChanged: (_) {}));
      _expectCurrent(tester, binding, 1);
      await tester.pumpWidget(Directionality(textDirection: .ltr, child: TestBox(width: 0, height: 0)));
      expect(binding.reachableNodes.where((node) => node.label.startsWith('page-')), isEmpty);
      final restored = PageController(initialPage: 2);
      addTearDown(restored.dispose);
      await tester.pumpWidget(_host(restored, []));
      _expectCurrent(tester, binding, 2);
    } finally {
      handle.dispose();
    }
  });
}
