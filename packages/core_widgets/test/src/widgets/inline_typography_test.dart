import 'package:core_widgets/base_widgets.dart' show Components, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

import '../../testing.dart';
import '../cores/div/support/el_test_app.dart';
import '../cores/selection/support/selection.dart' show mouseClick, kSelectionClickGap;

void main() {
  TextEngine engineOf(WidgetTester tester, Text text) =>
      tester.renderObject<RenderDiv>(find.byWidget(text)).content! as TextEngine;

  testWidgets('混排标题从本行拖到下一段再收回，选区高度和复制顺序不变', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const first = Text([
      'Text  ',
      H1('H1'),
      '  ',
      H2('H2'),
      '  ',
      H3('H3'),
      '  ',
      H4('H4'),
      '  ',
      H5('H5'),
      '  ',
      H6('H6'),
    ]);
    const second = H2(['Next', H6(' / 1')]);
    const capture = RepaintBoundary(child: first);
    const line = 'Text  H1  H2  H3  H4  H5  H6';
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Div(
            style: const Components().style.merge(
              const .new(
                fontFamily: 'Ahem',
                fontSize: 16,
                onSelection: .new(bgColor: .new(0xff3367d1), color: .new(0xffffffff)),
              ),
            ),
            child: SelectionArea(
              controller: controller,
              child: SizedBox(
                width: 640,
                child: Column(mainAxisSize: .min, crossAxisAlignment: .start, spacing: 16, children: [capture, second]),
              ),
            ),
          ),
        ),
      ),
    );

    final box = tester.renderObject<RenderDiv>(find.byWidget(first));
    final member = selectionParticipantOf(box)!;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byWidget(capture));
    final row = tester.getRect(find.byWidget(first));
    final next = tester.getRect(find.byWidget(second));
    final mouse = await tester.startGesture(row.centerLeft + const Offset(1, 0), kind: .mouse);
    addTearDown(mouse.removePointer);
    await tester.pump();
    for (final cross in [false, true, false]) {
      await mouse.moveTo((cross ? next : row).centerRight + const Offset(4, 0));
      await tester.pump();
      expect(controller.text, cross ? '$line\nNext / 1' : line);
      expect(tester.getRect(find.byWidget(first)), row);
      expect(tester.getRect(find.byWidget(second)), next);
      final rects = member.adjustedSelectionPaintRectsForRange(member.currentSelectionRange!);
      expect(rects.length, greaterThan(1));
      for (final rect in rects) {
        expect(rect.top, 0);
        expect(rect.bottom, row.height);
      }

      // Ahem 字形中心应为选中字色，小号标题上方也要铺满本行蓝底。
      final engine = engineOf(tester, first);
      final h6 = engine.boxesForRange(line.length - 1, line.length).single.toRect().center;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData())!;
          int rgba(int y) => bytes.getUint32((y * image.width + h6.dx.floor()) * 4);
          expect(rgba(h6.dy.floor()), 0xffffffff);
          expect(rgba(1), 0x3367d1ff);
        } finally {
          image.dispose();
        }
      });
    }
    await mouse.up();
  });

  testWidgets('本行、跨段和退回时上下标和按键文字的选区等高，按键内边距不着色', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const keys = [Kbd('Ctrl'), Kbd('C')];
    final first = P(['H', const Sub('2'), 'O πr', const Sup('2'), ' 按 ', keys.first, ' + ', keys.last, ' 复制']);
    final capture = RepaintBoundary(child: first);
    const second = Text('Next');
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Div(
            style: const Components().style.merge(
              const .new(
                fontFamily: 'Ahem',
                fontSize: 16,
                onSelection: .new(bgColor: .new(0xff3367d1), color: .new(0xffffffff)),
              ),
            ),
            child: SelectionArea(
              controller: controller,
              child: Column(mainAxisSize: .min, crossAxisAlignment: .start, spacing: 16, children: [capture, second]),
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byWidget(first));
    final next = tester.getRect(find.byWidget(second));
    final engine = engineOf(tester, first);
    final boxes = engine.painterForTest.inlinePlaceholderBoxes!;
    expect(boxes, hasLength(4));
    final widths = [
      boxes[0].toRect(),
      boxes[1].toRect(),
      for (final key in keys)
        engineOf(tester, key)
            .boxesForRange(0, (key.data! as String).length)
            .single
            .toRect()
            .shift(tester.getTopLeft(find.byWidget(key)) - row.topLeft + engineOf(tester, key).textPaintOrigin),
    ];
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byWidget(capture));
    final mouse = await tester.startGesture(row.centerLeft + const Offset(1, 0), kind: .mouse);
    addTearDown(mouse.removePointer);
    await tester.pump();
    for (final cross in [false, true, false]) {
      await mouse.moveTo((cross ? next : row).centerRight + const Offset(4, 0));
      await tester.pump();
      expect(controller.text, 'H2O πr2 按 Ctrl + C 复制${cross ? '\n\nNext' : ''}');
      // Chrome 的 sub/sup/kbd 按字符宽度与父行等高。逐像素检查，不只看文字是否变白。
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData())!;
          for (final box in widths) {
            for (var y = 0; y < row.height.floor(); y++) {
              for (var x = box.left.round(); x < box.right.round(); x++) {
                final rgba = bytes.getUint32((y * image.width + x) * 4);
                // 只允许选区蓝底与白字混合；不透明但被按键边框压暗也算缺口。
                if (rgba & 0xff != 255 || (rgba >> 8) & 0xff < 0xd1) {
                  fail('选区缺口 ($x, $y)，字框 $box，跨段 $cross，rgba=${rgba.toRadixString(16)}');
                }
              }
            }
          }
          for (final key in boxes.skip(2)) {
            expect(bytes.getUint8((key.left.ceil() + 2) * 4 + 3), lessThan(255));
            expect(bytes.getUint8((key.right.floor() - 2) * 4 + 3), lessThan(255));
          }
        } finally {
          image.dispose();
        }
      });
    }
    await mouse.moveTo(tester.getCenter(find.byWidget(keys.first)));
    await tester.pump();
    expect(controller.text, 'H2O πr2 按 Ct');
    final ctrl = selectionParticipantOf(tester.renderObject<RenderDiv>(find.byWidget(keys.first)))!;
    final partial = ctrl.adjustedSelectionPaintRectsForRange(ctrl.currentSelectionRange!).single;
    expect(partial.height, row.height);
    expect(partial.width, closeTo(widths[2].width / 2, .01));
    await mouse.up();
    await tester.pump(kSelectionClickGap);
    await mouseClick(tester, row.topLeft + widths.first.center, count: 2);
    expect(controller.text, 'H2O');
    await mouseClick(tester, tester.getCenter(find.byWidget(keys.first)), count: 3);
    expect(controller.text, 'H2O πr2 按 Ctrl + C 复制\n\n');
  });

  testWidgets('窄段落自动折行：每行独立计算带高，复制不插入软换行', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const body = Text([
      'a',
      H1('b'),
      Small('c'),
      ' ',
      Small('d'),
      B('ee'),
    ], style: .new(fontSize: 12, fontFamily: 'Ahem'));
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Div(
            style: const Components().style,
            child: SelectionArea(
              controller: controller,
              child: const SizedBox(width: 70, child: body),
            ),
          ),
        ),
      ),
    );
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'abc dee');
    final engine = engineOf(tester, body);
    expect(engine.painterForTest.computeLineMetrics(), hasLength(2));
    final rects = engine.selectionContent.selectionPaintRectsForRange(.new(start: 0, end: controller.text!.length));
    final bands = {for (final rect in rects) (rect.top, rect.bottom)};
    expect(bands, hasLength(2));
    expect(rects.first.bottom, rects.last.top);
    expect(rects.first.height, greaterThan(rects.last.height));
  });

  testWidgets('同一个 Text 订阅预设更新，合并段落内变量、实例样式和多层修饰', (tester) async {
    const color = Color(0xff245bca);
    const body = Text([
      H1(
        'A',
        style: .new(color: color),
        semanticsIdentifier: 'title',
      ),
      Mark(B('B')),
      Small('C'),
      Code('D'),
    ], style: .new(vars: {Tokens.h1: Style(fontWeight: .w500)}));
    for (final size in [28.0, 32.0, 20.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Div(
            style: const Components().style.merge(
              .new(
                vars: {Tokens.h1: Style(fontSize: size, color: .new(0xff000000))},
              ),
            ),
            child: body,
          ),
        ),
      );
      final engine = engineOf(tester, body);
      expect(engine.widgetSpans, isEmpty);
      final span = engine.painterForTest.text!;
      expect(span.toPlainText(), 'ABCD');
      TextSpan at(int offset) => span.getSpanForPosition(.new(offset: offset))! as TextSpan;
      expect(at(0).style?.fontSize, size);
      expect(at(0).style?.fontWeight, FontWeight.w500);
      expect(at(0).style?.color, color);
      expect(at(0).semanticsIdentifier, 'title');
      expect(at(1).style?.backgroundColor, isNotNull);
      expect(at(1).style?.fontWeight, FontWeight.bold);
      expect(at(2).style?.fontSize, 13);
      expect(at(2).style?.backgroundColor, isNull);
      expect(at(3).style?.fontFamily, 'monospace');
    }
  });

  testWidgets('有盒模型、位移、交互或独立选区的文字仍保留真实组件', (tester) async {
    var taps = 0;
    final link = H2('Link', event: Event(onTap: (_) => taps++));
    const keycap = Kbd('Ctrl');
    const index = Sub('2');
    const exponent = Sup('3');
    const ownSelection = H4(
      'local',
      style: .new(onSelection: .new(color: .new(0xff123456))),
    );
    final body = Text([H1('A'), keycap, index, exponent, link, ownSelection]);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(style: const Components().style, child: body),
      ),
    );
    expect(engineOf(tester, body).widgetSpans.map((span) => span.child), [keycap, index, exponent, link, ownSelection]);
    await tester.tap(find.byWidget(link));
    expect(taps, 1);
  });
}
