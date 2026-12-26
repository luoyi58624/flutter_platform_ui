import 'dart:convert';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' as flutter show Positioned;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import 'diagnostics.dart';

void main() {
  testWidgets('选区宿主与图片占位共用内核 Stack，分别保留越界反馈和默认裁剪', (tester) async {
    final placeholder = Div();
    final image = Image.memory(
      base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4AWMAAQAABQABDQottAAAAABJRU5ErkJggg=='),
      width: 48,
      height: 32,
      placeholder: placeholder,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: DocsSelection(child: Center(child: image)),
      ),
    );
    final host = tester.element(find.byWidget(image)).findAncestorWidgetOfExactType<Stack>();
    expect(host?.clipBehavior, Clip.none);
    final overlay = tester.element(find.byWidget(placeholder));
    expect(overlay.findAncestorWidgetOfExactType<Stack>()?.clipBehavior, Clip.hardEdge);
    expect(overlay.findAncestorWidgetOfExactType<Positioned>(), isNotNull);
    expect(tester.getSize(find.byWidget(placeholder)), Size(48, 32));
  });

  testWidgets('Stack 同时接受原生和百分比定位声明', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: '25%',
              top: 12,
              width: 40,
              height: 30,
              child: TestBox(key: ValueKey('custom')),
            ),
            flutter.Positioned(right: 8, bottom: 10, width: 20, height: 24, child: TestBox(key: ValueKey('official'))),
          ],
        ),
      ),
    );
    final render = tester.renderObject<RenderBox>(find.byType(Stack));
    final child = tester.renderObject<RenderBox>(find.byKey(const ValueKey('custom')));
    expect(child.parent, same(render));
    expect(child.parentData, isA<StackParentData>());
    expect(tester.getTopLeft(find.byKey(const ValueKey('custom'))), const Offset(200, 12));
    expect(tester.getBottomRight(find.byKey(const ValueKey('official'))), const Offset(792, 590));
  });

  testWidgets('有序非零层级零排序，换层不 layout 或更换 RenderObject', (tester) async {
    Widget build(int z) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            zIndex: z,
            child: const TestBox(key: ValueKey('a'), width: 30, height: 30),
          ),
          const Positioned(zIndex: 10, child: TestBox(key: ValueKey('b'), width: 30, height: 30)),
        ],
      ),
    );
    await tester.pumpWidget(build(0));
    final render = tester.renderObject<RenderBox>(find.byType(Stack));
    final child = tester.renderObject<RenderBox>(find.byKey(const ValueKey('a')));
    expect(render.debugUsesDefaultLayerOrder, isTrue);
    final resolves = render.debugLayerOrderRebuildCount;
    await tester.pumpWidget(build(5));
    expect(render.debugNeedsLayout, isFalse);
    expect(render.debugUsesDefaultLayerOrder, isTrue);
    expect(render.debugLayerOrderRebuildCount, resolves);
    await tester.pumpWidget(build(11));
    expect(render.debugNeedsLayout, isFalse);
    expect(tester.renderObject(find.byKey(const ValueKey('a'))), same(child));
    expect(render.debugChildrenInPaintOrder.last, same(child));
    await tester.pumpWidget(build(-1));
    expect(render.debugChildrenInPaintOrder, isNot(contains(child)));
    expect(render.debugNeedsLayout, isFalse);
  });
}
