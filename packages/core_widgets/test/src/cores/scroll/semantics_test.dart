import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/semantics.dart';

enum _Mode { eager, builder, recycler }

const _rowExtent = 60.0;
const _count = 40;
const _viewport = Size(300, 240);

Div _row(int index, Axis axis) => .new(
  style: axis == .vertical ? .new(height: _rowExtent) : .new(width: _rowExtent),
  semantics: .new(container: true, label: 'row-$index'),
);

Widget _host(Widget child) => Directionality(
  textDirection: .ltr,
  child: ScrollConfiguration(behavior: ScrollBehavior().copyWith(overscroll: false, scrollbars: false), child: child),
);

Widget _list(
  _Mode mode,
  GlobalKey<ScrollState> controller, {
  Axis axis = .vertical,
  bool reverse = false,
  int count = _count,
}) {
  return switch (mode) {
    .eager => Scroll(
      key: controller,
      scrollAxis: axis,
      reverse: reverse,
      children: <Widget>[for (var i = 0; i < count; i++) _row(i, axis)],
    ),
    .builder => Scroll(
      key: controller,
      scrollAxis: axis,
      reverse: reverse,
      semanticChildCount: count,
      children: [
        VirtualList.builder(
          scrollCacheExtent: const .pixels(0),
          itemCount: count,
          stretch: true,
          itemBuilder: (_, i) => _row(i, axis),
        ),
      ],
    ),
    .recycler => Scroll(
      key: controller,
      scrollAxis: axis,
      reverse: reverse,
      semanticChildCount: count,
      children: [
        VirtualList.recycler(
          scrollCacheExtent: const .pixels(0),
          itemCount: count,
          stretch: true,
          maxRecycledItems: 2,
          itemBuilder: (_, ValueListenable<int> index) =>
              ValueListenableBuilder<int>(valueListenable: index, builder: (_, value, _) => _row(value, axis)),
        ),
      ],
    ),
  };
}

GlobalKey<ScrollState> _controller() {
  final controller = GlobalKey<ScrollState>();
  return controller;
}

void _setView(WidgetTester tester, double ratio, [Size size = _viewport]) {
  tester.view.devicePixelRatio = ratio;
  tester.view.physicalSize = size * ratio;
  addTearDown(tester.view.reset);
}

/// 当前绘制中的行：复用列表的停放子树仍挂载，只取真正画在视口里的那一份。
Finder? _paintedRow(WidgetTester tester, String label, Rect clip) {
  final elements = find
      .byWidgetPredicate((widget) => widget is Div && widget.semantics?.properties.label == label)
      .evaluate()
      .where((element) {
        final box = element.renderObject;
        if (box is! RenderBox || !box.attached || !box.hasSize) return false;
        final rect = tester.getRect(find.byElementPredicate((e) => identical(e, element)));
        final visible = rect.intersect(clip);
        return visible.width > 0.5 && visible.height > 0.5;
      })
      .toList();
  expect(elements.length, lessThanOrEqualTo(1), reason: '$label 在视口内只能绘制一份');
  if (elements.isEmpty) return null;
  return find.byElementPredicate((e) => identical(e, elements.single));
}

/// 逐行对照提交几何与绘制几何，并反向检查视口内没有停在旧位置的语义行。
int _expectRows(WidgetTester tester, ElSemanticsTestBinding binding, String prefix, int count, Rect clip) {
  final ratio = tester.view.devicePixelRatio;
  final painted = <String>{};
  for (var i = 0; i < count; i++) {
    final label = '$prefix$i';
    final finder = _paintedRow(tester, label, clip);
    if (finder == null) continue;
    final paint = tester.getRect(finder);
    final visible = paint.intersect(clip);
    final point = physicalSemanticsRect(tester, visible).center;
    if (visible == paint) {
      binding.expectGeometry(tester, finder, logicalRect: visible);
      expect(binding.hitTestWindowsSemantics(point)?.label, label);
    } else {
      // 部分裁剪的行在 Windows AXTree 上的偏移是 SDK 层问题，见下方 skip 用例；这里只核对提交树。
      expectSemanticsRect(
        binding.submittedRect(tester.getSemantics(finder).id),
        physicalSemanticsRect(tester, visible),
      );
    }
    expect(binding.hitTestSemantics(point)?.label, label);
    painted.add(label);
  }
  final physicalClip = physicalSemanticsRect(tester, clip).deflate(.5 * ratio);
  final labels = <String>[];
  for (final node in binding.reachableNodes) {
    if (!node.label.startsWith(prefix)) continue;
    labels.add(node.label);
    final rect = binding.submittedRect(node.id).intersect(physicalClip);
    if (rect.width > 0 && rect.height > 0) {
      expect(painted, contains(node.label), reason: '视口内的语义行必须对应实际绘制的行');
    }
  }
  expect(labels.toSet().length, labels.length, reason: '同一业务行不能出现重复语义节点');
  return painted.length;
}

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

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  for (final ratio in [1.0, 1.75]) {
    for (final axis in Axis.values) {
      for (final reverse in [false, true]) {
        for (final mode in _Mode.values) {
          testWidgets('滚动后可见行几何与命中同步 axis=${axis.name} reverse=$reverse mode=${mode.name} dpr=$ratio', (tester) async {
            _setView(tester, ratio);
            final controller = _controller();
            await tester.pumpWidget(_host(_list(mode, controller, axis: axis, reverse: reverse)));
            final clip = Offset.zero & _viewport;
            final max = controller.currentState!.maxScrollExtent;
            for (final offset in [0.0, 37.0, 60.0, 125.0, 420.0, 900.0, max, 333.0, 0.0]) {
              controller.currentState!.jumpTo(offset);
              await tester.pump();
              expect(_expectRows(tester, binding, 'row-', _count, clip), greaterThanOrEqualTo(4));
              expect(tester.takeException(), isNull);
            }
          });
        }
      }
    }
  }

  for (final axis in Axis.values) {
    testWidgets('语义滚动动作真实滚动并同步位置、范围与边界动作 axis=${axis.name}', (tester) async {
      _setView(tester, 1);
      final controller = _controller();
      await tester.pumpWidget(_host(_list(.eager, controller, axis: axis)));
      final forward = axis == .vertical ? SemanticsAction.scrollUp : SemanticsAction.scrollLeft;
      final backward = axis == .vertical ? SemanticsAction.scrollDown : SemanticsAction.scrollRight;
      final clip = Offset.zero & _viewport;

      var data = _scrollNode(tester).getSemanticsData();
      expect(data.scrollPosition, 0);
      expect(data.scrollExtentMin, 0);
      expect(data.scrollExtentMax, controller.currentState!.maxScrollExtent);
      expect(data.scrollChildCount, _count);
      expect(data.hasAction(forward), isTrue);
      expect(data.hasAction(backward), isFalse);

      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      owner.performAction(_scrollNode(tester).id, forward);
      await tester.pumpAndSettle();
      final scrolled = controller.currentState!.offset;
      expect(scrolled, greaterThan(0));
      data = _scrollNode(tester).getSemanticsData();
      expect(data.scrollPosition, scrolled);
      expect(data.scrollIndex, (scrolled / _rowExtent).floor());
      expect(data.hasAction(backward), isTrue);
      expect(_expectRows(tester, binding, 'row-', _count, clip), greaterThanOrEqualTo(4));

      controller.currentState!.jumpTo(controller.currentState!.maxScrollExtent);
      await tester.pump();
      data = _scrollNode(tester).getSemanticsData();
      expect(data.scrollPosition, controller.currentState!.maxScrollExtent);
      expect(data.hasAction(forward), isFalse);
      owner.performAction(_scrollNode(tester).id, backward);
      await tester.pumpAndSettle();
      expect(controller.currentState!.offset, lessThan(controller.currentState!.maxScrollExtent));
      expect(_scrollNode(tester).getSemanticsData().scrollPosition, controller.currentState!.offset);
      expect(_expectRows(tester, binding, 'row-', _count, clip), greaterThanOrEqualTo(4));
    });
  }

  testWidgets('预取行不占读屏的首个可见序号，跳转后报告实际行号', (tester) async {
    _setView(tester, 1);
    final controller = _controller();
    await tester.pumpWidget(
      _host(
        Scroll(
          key: controller,
          semanticChildCount: _count,
          children: [
            VirtualList.builder(itemCount: _count, itemExtent: _rowExtent, itemBuilder: (_, i) => _row(i, .vertical)),
          ],
        ),
      ),
    );
    controller.currentState!.jumpTo(750);
    await tester.pump();
    final data = _scrollNode(tester).getSemanticsData();
    expect(data.scrollChildCount, _count);
    expect(data.scrollIndex, 12);
  });

  for (final mode in [_Mode.eager, _Mode.recycler]) {
    testWidgets('滚动后才开启语义、重启语义、改变视口及热重载 mode=${mode.name}', semanticsEnabled: false, (tester) async {
      _setView(tester, 1.75);
      final controller = _controller();
      await tester.pumpWidget(_host(_list(mode, controller)));
      controller.currentState!.jumpTo(420);
      await tester.pump();
      expect(binding.batches, 0);
      final first = tester.ensureSemantics();
      try {
        await tester.pump();
        expect(_expectRows(tester, binding, 'row-', _count, Offset.zero & _viewport), greaterThanOrEqualTo(4));
      } finally {
        first.dispose();
      }
      await tester.pump();
      controller.currentState!.jumpTo(125);
      await tester.pump();
      final second = tester.ensureSemantics();
      try {
        await tester.pump();
        expect(_expectRows(tester, binding, 'row-', _count, Offset.zero & _viewport), greaterThanOrEqualTo(4));
        const larger = Size(360, 300);
        tester.view.physicalSize = larger * 1.75;
        await tester.pump();
        expect(_expectRows(tester, binding, 'row-', _count, Offset.zero & larger), greaterThanOrEqualTo(5));
        await reassembleSemantics(tester);
        expect(_expectRows(tester, binding, 'row-', _count, Offset.zero & larger), greaterThanOrEqualTo(5));
        controller.currentState!.jumpTo(0);
        await tester.pump();
        expect(_expectRows(tester, binding, 'row-', _count, Offset.zero & larger), greaterThanOrEqualTo(5));
      } finally {
        second.dispose();
      }
    });
  }

  testWidgets('嵌套横向滚动与部分裁剪的行几何同步，往返后与冷启动一致', (tester) async {
    _setView(tester, 1.75);
    final outer = _controller();
    final inner = _controller();
    await tester.pumpWidget(
      _host(
        Scroll(
          key: outer,
          children: <Widget>[
            for (var i = 0; i < 3; i++) _row(i, .vertical),
            SizedBox(
              height: 80,
              child: Scroll(
                key: inner,
                scrollAxis: .horizontal,
                children: [
                  for (var j = 0; j < 12; j++)
                    Div(
                      style: .new(width: 70),
                      semantics: .new(container: true, label: 'cell-$j'),
                    ),
                ],
              ),
            ),
            for (var i = 3; i < 20; i++) _row(i, .vertical),
          ],
        ),
      ),
    );
    Map<String, Rect> snapshot() => {
      for (final node in binding.reachableNodes)
        if (node.label.startsWith('row-') || node.label.startsWith('cell-')) node.label: binding.submittedRect(node.id),
    };
    final initial = snapshot();
    expect(initial.length, greaterThanOrEqualTo(6));
    final clip = Offset.zero & _viewport;
    for (final (o, i) in [(35.0, 0.0), (35.0, 105.0), (150.0, 250.0), (215.0, 40.0), (0.0, 0.0)]) {
      outer.currentState!.jumpTo(o);
      inner.currentState!.jumpTo(i);
      await tester.pump();
      expect(_expectRows(tester, binding, 'row-', 20, clip), greaterThanOrEqualTo(2));
      final innerClip = tester.getRect(find.byType(Scroll).last).intersect(clip);
      expect(_expectRows(tester, binding, 'cell-', 12, innerClip), greaterThanOrEqualTo(3));
    }
    expect(snapshot(), initial, reason: '往返滚动不能积累过期几何');
  });

  for (final mode in _Mode.values) {
    testWidgets('条目增删、隐藏与恢复后旧节点消失 mode=${mode.name}', (tester) async {
      _setView(tester, 1);
      final controller = _controller();
      Widget host({int count = _count, bool visible = true}) =>
          _host(visible ? _list(mode, controller, count: count) : Div(style: .new(width: 0, height: 0)));
      int rows() => binding.reachableNodes.where((node) => node.label.startsWith('row-')).length;
      final clip = Offset.zero & _viewport;

      await tester.pumpWidget(host());
      controller.currentState!.jumpTo(300);
      await tester.pump();
      expect(_expectRows(tester, binding, 'row-', _count, clip), greaterThanOrEqualTo(4));

      await tester.pumpWidget(host(count: 3));
      await tester.pump();
      expect(controller.currentState!.offset, 0);
      expect(rows(), 3);
      expect(_expectRows(tester, binding, 'row-', _count, clip), 3);

      await tester.pumpWidget(host(visible: false));
      expect(rows(), 0);

      await tester.pumpWidget(host());
      await tester.pump();
      expect(_expectRows(tester, binding, 'row-', _count, clip), greaterThanOrEqualTo(4));
      expect(_scrollNode(tester).getSemanticsData().scrollPosition, controller.currentState!.offset);
    });
  }
}
