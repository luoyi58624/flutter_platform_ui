// 移动端拖拽经过空白处时放大镜焦点跳到最上方的回归测试。
//
// 问题：长按选中下方段落后，手指向上移到段落间空白处，放大镜焦点（跟随
// _focus 端点）没有停留在原段落，而是被空白解析吸到了最上方段落，导致
// 放大镜内容跳到最上面。

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/el_test_app.dart';

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: Style(alignment: Alignment.topLeft),
        child: child,
      ),
    ),
  );
}

RenderSelectionView _selectionRender(WidgetTester tester) {
  return tester.allRenderObjects.whereType<RenderSelectionView>().first;
}

void main() {
  group('移动端放大镜空白处跳跃', () {
    testWidgets('向上拖到段落间空白处，放大镜焦点不应跳到最上方段落', (tester) async {
      final controller = SelectionController();
      const topText = 'top paragraph text';
      const midText = 'middle paragraph text';
      const bottomText = 'bottom paragraph text';

      await tester.pumpWidget(
        _app(
          DocsSelection(
            controller: controller,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Div(key: Key('top'), child: topText),
                Div(style: Style(height: 80)),
                Div(key: Key('mid'), child: midText),
                Div(style: Style(height: 80)),
                Div(key: Key('bottom'), child: bottomText),
              ],
            ),
          ),
        ),
      );

      // 在 bottom 段落中心长按选词。
      final pressPos = tester.getCenter(find.byKey(const Key('bottom')));
      final gesture = await tester.startGesture(pressPos, kind: PointerDeviceKind.touch);
      addTearDown(gesture.removePointer);
      await tester.pump(const Duration(milliseconds: 450));

      expect(controller.text, isNotNull, reason: '前置：长按应选中词');
      final selectedWord = controller.text ?? '';
      expect(selectedWord, isNotEmpty);
      expect(bottomText.contains(selectedWord), isTrue, reason: '选中的词应来自 bottom 段落');

      final initialFocus = _selectionRender(tester).magnifierLineGeometryForDrag();
      expect(initialFocus, isNotNull);
      final initialLineTop = initialFocus!.line.lineTop;

      // 向上移动到 top 和 mid 段落之间的空白处。
      final topRect = tester.getRect(find.byKey(const Key('top')));
      final blankY = topRect.bottom + 40;
      final blankX = pressPos.dx;
      await gesture.moveTo(Offset(blankX, blankY));
      await tester.pump();

      final afterMoveFocus = _selectionRender(tester).magnifierLineGeometryForDrag();

      // 修复后：放大镜焦点应保持在原段落附近，不应跳到最上方段落。
      expect(afterMoveFocus, isNotNull);
      expect(
        (afterMoveFocus!.line.lineTop - initialLineTop).abs(),
        lessThanOrEqualTo(10.0),
        reason: '手指在 top/mid 之间空白处时，放大镜焦点不应跳到最上方段落',
      );

      await gesture.up();
      await tester.pump();
    });

    testWidgets('拖动 end handle 向上到段落间空白处，放大镜焦点不应跳到最上方段落', (tester) async {
      final controller = SelectionController();
      const topText = 'top paragraph text';
      const midText = 'middle paragraph text';
      const bottomText = 'bottom paragraph text';

      await tester.pumpWidget(
        _app(
          DocsSelection(
            controller: controller,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Div(key: Key('top'), child: topText),
                Div(style: Style(height: 80)),
                Div(key: Key('mid'), child: midText),
                Div(style: Style(height: 80)),
                Div(key: Key('bottom'), child: bottomText),
              ],
            ),
          ),
        ),
      );

      // 在 bottom 段落中心长按选词后，直接开始拖动 end handle（不抬手，
      // 避免移动档选区在 tap up 时被清空）。
      final pressPos = tester.getCenter(find.byKey(const Key('bottom')));
      final gesture = await tester.startGesture(pressPos, kind: PointerDeviceKind.touch);
      addTearDown(gesture.removePointer);
      await tester.pump(const Duration(milliseconds: 450));

      expect(controller.text, isNotNull, reason: '前置：长按应选中词');
      final selectedWord = controller.text ?? '';
      expect(selectedWord, isNotEmpty);

      final render = _selectionRender(tester);
      final initialFocus = render.magnifierLineGeometryForDrag();
      expect(initialFocus, isNotNull);
      final initialLineTop = initialFocus!.line.lineTop;

      // 拖动 end handle 向上到 top/mid 之间的空白处。
      final topRect = tester.getRect(find.byKey(const Key('top')));
      final blankY = topRect.bottom + 40;
      final blankX = pressPos.dx;

      render.session.beginHandleDrag(
        SelectionHandleSide.end,
        render.session.endpointsListenable.value!.end.globalBottom + const Offset(0, 10),
      );
      // 抬掉 body 手势的 pointer，避免它继续干扰 handle 拖动会话。
      await gesture.up();
      await tester.pump();
      render.session.updateHandleDrag(Offset(blankX, blankY));
      await tester.pump();

      final afterMoveFocus = render.magnifierLineGeometryForDrag();

      // 修复后：放大镜焦点应保持在原段落附近，不应跳到最上方段落。
      expect(afterMoveFocus, isNotNull);
      expect(
        (afterMoveFocus!.line.lineTop - initialLineTop).abs(),
        lessThanOrEqualTo(10.0),
        reason: '拖动 end handle 到 top/mid 之间空白处时，放大镜焦点不应跳到最上方段落',
      );

      render.session.endHandleDrag();
      await tester.pump();
    });
  });
}
