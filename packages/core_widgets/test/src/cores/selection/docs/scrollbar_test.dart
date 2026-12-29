import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/el_test_app.dart';
import '../support/selection.dart';

void main() {
  for (final virtual in [false, true]) {
    testWidgets('${virtual ? '虚拟' : '常驻'}文档：按下滑块、来回拖动和点击轨道均保留跨段选区', (tester) async {
      final selection = SelectionController();
      final scroll = GlobalKey<ScrollState>();
      addTearDown(selection.dispose);
      final clipboard = mockClipboard(tester);
      Widget paragraph(int i) => Text('第$i段正文', key: ValueKey(i), style: Style(fontSize: 20, lineHeight: 1));
      Finder row(int i) => find.byKey(ValueKey(i), skipOffstage: false);
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 200,
              child: DocsSelection(
                controller: selection,
                child: virtual
                    ? Scroll(
                        key: scroll,
                        children: [
                          VirtualList.builder(
                            scrollCacheExtent: const .pixels(0),
                            itemCount: 60,
                            itemBuilder: (_, i) => paragraph(i),
                          ),
                        ],
                      )
                    : Scroll(key: scroll, children: .generate(60, paragraph)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await mouseDrag(tester, caretPoint(tester, row(2), 2), caretPoint(tester, row(4), 3));
      final expected = '段正文\n第3段正文\n第4段';
      expect(selection.text, expected);

      // 悬停唤出桌面滚动条，用真实滑块命中确认落点，不能用 jumpTo 代替按下。
      final bar = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);
      final painter = tester.widget<CustomPaint>(bar).foregroundPainter! as ScrollbarPainter;
      final bounds = tester.getRect(bar);
      final thumb = bounds.topRight + Offset(-painter.crossAxisMargin - painter.thickness / 2, 10);
      final mouse = await tester.createGesture(kind: .mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: bounds.center);
      await mouse.moveTo(thumb);
      await tester.pumpAndSettle();
      expect(painter.hitTestOnlyThumbInteractive(thumb - bounds.topLeft, .mouse), isTrue);
      expect(selection.text, expected);

      await mouse.down(thumb);
      await tester.pump();
      expect(scroll.currentState!.offset, 0);
      expect(selection.text, expected, reason: '仅按下滑块、尚未移动鼠标时不得清空选区');

      await mouse.moveBy(Offset(0, 100));
      await tester.pump();
      expect(scroll.currentState!.offset, greaterThan(bounds.height));
      if (virtual) expect(row(4), findsNothing, reason: '选区末段已经卸载');
      expect(selection.text, expected, reason: '拖动滑块不应改选其他字符');
      await mouse.up();
      await tester.pump(kSelectionClickGap);
      await pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), expected, reason: '选区离屏后仍可复制原文');

      final movedThumb = thumb + Offset(0, painter.getThumbScrollOffset());
      await mouse.down(movedThumb);
      await mouse.moveTo(thumb);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(scroll.currentState!.offset, closeTo(0, 0.01));
      expect(selection.text, expected);
      expect(participantRange(tester, row(2)), TextRange(start: 2, end: 5));
      expect(participantRange(tester, row(3)), TextRange(start: 0, end: 5));
      expect(participantRange(tester, row(4)), TextRange(start: 0, end: 3));

      final track = Offset(thumb.dx, bounds.center.dy);
      await mouse.moveTo(track);
      await mouse.down(track);
      await tester.pump();
      expect(selection.text, expected, reason: '按下轨道也不应清空选区');
      await mouse.up();
      await tester.pumpAndSettle();
      expect(scroll.currentState!.offset, greaterThan(0), reason: '点击轨道仍可定位');
      expect(selection.text, expected);

      await tester.pump(kSelectionClickGap);
      final blank = track - Offset(painter.thickness / 2 + painter.crossAxisMargin + 1, 0);
      await mouse.moveTo(blank);
      await mouse.down(blank);
      await mouse.up();
      await tester.pump();
      expect(selection.text, isNull, reason: '紧邻滚动条的正文空白仍可点击清空选区');
    }, variant: TargetPlatformVariant.only(.windows));
  }
}
