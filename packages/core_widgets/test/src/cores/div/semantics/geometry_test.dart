import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/semantics.dart';

const _box = ValueKey('geometry-box');
const _leaf = ValueKey('geometry-leaf');

void _setView(WidgetTester tester, double ratio) {
  tester.view.devicePixelRatio = ratio;
  tester.view.physicalSize = const Size(600, 400) * ratio;
  addTearDown(tester.view.reset);
}

void _expectBothHits(ElSemanticsTestBinding binding, Offset physicalPoint, int id) {
  expect(binding.hitTestSemantics(physicalPoint)?.id, id);
  expect(binding.hitTestWindowsSemantics(physicalPoint)?.id, id);
}

void main() {
  final binding = ElSemanticsTestBinding();
  setUp(binding.resetSemanticsRecords);

  for (final ratio in [1.0, 1.75]) {
    for (final direction in TextDirection.values) {
      testWidgets('container excludes margin and captures padding, child follows direction dpr=$ratio $direction', (
        tester,
      ) async {
        _setView(tester, ratio);
        Widget tree(double margin) => Directionality(
          textDirection: direction,
          child: Stack(
            children: [
              Positioned(
                left: 40,
                top: 30,
                child: Div(
                  key: _box,
                  semantics: Semantics(container: true, explicitChildNodes: true, label: 'box'),
                  style: Style(
                    width: 120,
                    height: 80,
                    margin: EdgeInsets.fromLTRB(margin, 12, 14, 16),
                    padding: const EdgeInsets.fromLTRB(8, 6, 10, 12),
                    direction: direction,
                    alignment: AlignmentDirectional.topStart,
                  ),
                  child: Div(
                    key: _leaf,
                    semantics: Semantics(container: true, label: 'leaf'),
                    style: const Style(width: 30, height: 20),
                  ),
                ),
              ),
            ],
          ),
        );
        for (final margin in [10.0, 24.0, 10.0]) {
          await tester.pumpWidget(tree(margin));
          final box = binding.expectSubmittedFields(tester, find.byKey(_box), {#label: 'box'});
          final leaf = binding.expectSubmittedFields(tester, find.byKey(_leaf), {#label: 'leaf'});
          // 预期来自盒模型合同；getRect(Div) 还包含 margin，不能直接当可见盒。
          final expectedBox = Rect.fromLTWH(40 + margin, 42, 120, 80);
          final expectedLeaf = Rect.fromLTWH(expectedBox.left + (direction == .ltr ? 8 : 80), 48, 30, 20);
          expectSemanticsRect(binding.submittedRect(box.id), physicalSemanticsRect(tester, expectedBox));
          expectSemanticsRect(binding.submittedWindowsRect(box.id), physicalSemanticsRect(tester, expectedBox));
          expectSemanticsRect(tester.getRect(find.byKey(_leaf)), expectedLeaf);
          binding.expectGeometry(tester, find.byKey(_leaf));
          _expectBothHits(binding, expectedLeaf.center * ratio, leaf.id);
          _expectBothHits(binding, (expectedBox.bottomRight - const Offset(2, 2)) * ratio, box.id);
          expect(binding.hitTestSemantics(Offset(41, 43) * ratio)?.id, isNot(box.id), reason: '外边距不能扩大语义容器');
        }
      });
    }

    for (final container in [false, true]) {
      testWidgets('nested transform composition uses independent numeric geometry dpr=$ratio container=$container', (
        tester,
      ) async {
        _setView(tester, ratio);
        Widget tree(double scale, double shift) => Directionality(
          textDirection: .ltr,
          child: Stack(
            children: [
              Positioned(
                left: 30,
                top: 40,
                child: Div(
                  style: Style(transform: Transform.scale(scale), transformOrigin: Alignment.topLeft),
                  child: Div(
                    semantics: container ? Semantics(container: true, explicitChildNodes: true) : null,
                    style: Style(
                      width: 180,
                      height: 120,
                      padding: const EdgeInsets.all(10),
                      transform: Transform.translate(shift, 7),
                      transformOrigin: Alignment.topLeft,
                    ),
                    child: Div(
                      key: _leaf,
                      semantics: Semantics(container: true, label: 'leaf'),
                      style: const Style(width: 40, height: 20),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        for (final (scale, shift) in [(1.0, 0.0), (1.5, 16.0), (.75, 4.0), (1.0, 0.0)]) {
          await tester.pumpWidget(tree(scale, shift));
          final record = binding.expectSubmittedFields(tester, find.byKey(_leaf), {#label: 'leaf'});
          final expected = Rect.fromLTWH(30 + scale * (10 + shift), 40 + scale * 17, 40 * scale, 20 * scale);
          expectSemanticsRect(tester.getRect(find.byKey(_leaf)), expected);
          expectSemanticsRect(binding.submittedRect(record.id), physicalSemanticsRect(tester, expected));
          expectSemanticsRect(binding.submittedWindowsRect(record.id), physicalSemanticsRect(tester, expected));
          _expectBothHits(binding, expected.center * ratio, record.id);
        }
      });
    }

    testWidgets('hard clipping updates submitted bounds and removes fully hidden descendants dpr=$ratio', (
      tester,
    ) async {
      _setView(tester, ratio);
      Widget tree(double shift) => Directionality(
        textDirection: .ltr,
        child: Stack(
          children: [
            Positioned(
              left: 40,
              top: 30,
              child: TestBox(
                width: 100,
                height: 80,
                child: Div(
                  style: Style(clipBehavior: .hardEdge),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: 160,
                    maxWidth: 160,
                    minHeight: 100,
                    maxHeight: 100,
                    child: Div(
                      style: Style(
                        width: 160,
                        height: 100,
                        transform: Transform.translate(shift, 0),
                        transformOrigin: Alignment.topLeft,
                      ),
                      child: TestFrame(
                        alignment: Alignment.topLeft,
                        child: Div(
                          key: _leaf,
                          semantics: Semantics(container: true, label: 'clipped'),
                          style: const Style(width: 60, height: 40),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      var checks = 0;
      for (final shift in [0.0, 70.0, 120.0, 0.0]) {
        await tester.pumpWidget(tree(shift));
        final visible = tester.getRect(find.byKey(_leaf)).intersect(const Rect.fromLTWH(40, 30, 100, 80));
        final nodes = binding.reachableNodes.where((node) => node.label == 'clipped').toList();
        if (visible.width > 0 && visible.height > 0) {
          expect(nodes, hasLength(1));
          expectSemanticsRect(binding.submittedRect(nodes.single.id), physicalSemanticsRect(tester, visible));
          expect(binding.hitTestSemantics(visible.center * ratio)?.id, nodes.single.id);
          checks++;
        } else {
          expect(nodes, isEmpty, reason: '完全裁剪的节点不能继续占据命中区域');
        }
      }
      expect(checks, 3, reason: '必须实际核对初始、部分裁剪和恢复三个状态');
    });

    testWidgets('overlap follows paint order, exclusions reveal the lower target dpr=$ratio', (tester) async {
      _setView(tester, ratio);
      Widget layer(String name, bool excluded) => Positioned(
        left: 50,
        top: 50,
        child: Div(
          key: ValueKey(name),
          semantics: Semantics(container: true, label: name, exclude: excluded),
          style: const Style(width: 120, height: 80),
        ),
      );
      Widget tree(bool reverse, bool excludeFront) => Directionality(
        textDirection: .ltr,
        child: Stack(
          children: [
            if (reverse) layer('second', false),
            layer('first', reverse && excludeFront),
            if (!reverse) layer('second', excludeFront),
          ],
        ),
      );
      for (final (reverse, excluded) in [(false, false), (true, false), (true, true), (false, false)]) {
        await tester.pumpWidget(tree(reverse, excluded));
        final foreground = reverse ? (excluded ? 'second' : 'first') : 'second';
        final point = const Offset(80, 80) * ratio;
        expect(binding.hitTestSemantics(point)?.label, foreground);
      }
    });
  }
}
