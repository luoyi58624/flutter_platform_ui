import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/el_test_app.dart';

/// 精确复现 _textAlignDemo 的选区重叠问题

void main() {
  // 测试所有 4 种 textAlign
  for (final (name, align) in [
    ('start', TextAlign.start),
    ('center', TextAlign.center),
    ('end', TextAlign.end),
    ('justify', TextAlign.justify),
  ]) {
    testWidgets('_textAlignDemo $name - no cross-line overlaps', (tester) async {
      const sample = '每一次对齐都是内容层级的宣言。start 靠开始边、center 居中、end 靠结束边、justify 两端顶到边。';
      final controller = SelectionController();
      final key = Key(name);

      await tester.pumpWidget(
        ElTestApp(
          home: ElTestScaffold(
            body: Div(
              style: Style(alignment: Alignment.center),
              child: Div(
                style: Style(width: 250),
                child: DocsSelection(
                  controller: controller,
                  child: Div(
                    key: key,
                    style: Style(
                      width: '100%',
                      minHeight: 68,
                      bgColor: const Color(0xFFF8FAFC),
                      border: const .all(borderColor: Color(0xFFE2E8F0)),
                      borderRadius: const BorderRadius.all(Radius.elliptical(6, 6)),
                      padding: const .symmetric(horizontal: 10, vertical: 8),
                      fontSize: 12,
                      lineHeight: 1.55,
                      textAlign: align,
                    ),
                    child: sample,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.selectAll();
      await tester.pump();

      final render = tester.renderObject(find.byKey(key));
      final rects = selectionParticipantOf((render as RenderDiv))!
          .adjustedSelectionPaintRectsForRange(const ui.TextRange(start: 0, end: 1000));

      expect(rects.length, greaterThan(1));
      expectNoAreaOverlap(rects, label: name);
    });
  }
}

/// 任意两 rect 的交集宽高均不得同时超过容差（否则半透明选区叠加出深色带）。
void expectNoAreaOverlap(List<Rect> rects, {String? label}) {
  for (int i = 0; i < rects.length; i++) {
    for (int j = i + 1; j < rects.length; j++) {
      final overlap = rects[i].intersect(rects[j]);
      final hasArea = overlap.width > 0.01 && overlap.height > 0.01;
      expect(
        hasArea,
        isFalse,
        reason:
            '${label == null ? '' : '$label: '}rect[$i]=${rects[i]} 与 rect[$j]=${rects[j]} '
            '交集 ${overlap.width.toStringAsFixed(2)}x${overlap.height.toStringAsFixed(2)}',
      );
    }
  }
}
