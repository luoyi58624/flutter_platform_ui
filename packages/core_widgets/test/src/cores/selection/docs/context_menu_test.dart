import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_finders.dart' show ElTextFinders;
import '../support/el_test_app.dart';
import '../support/selection.dart';

void main() {
  void check(String location, int row, Offset Function(Rect) target, {bool keep = true, bool full = false}) {
    testWidgets('跨段拖选后右键$location：${keep ? '保留选区并可复制' : '按下即取消选区'}', (tester) async {
      final selection = SelectionController();
      addTearDown(selection.dispose);
      final clipboard = mockClipboard(tester);
      final paragraphs = ['车厢里有七八个人', '下一站', '再过三座桥', '未选正文'];
      Finder paragraph(int i) => find.byKey(ValueKey(i));
      await tester.pumpWidget(
        ElTestApp(
          home: DocsSelection(
            controller: selection,
            child: Scroll(
              builder: (context, viewport) => Padding(padding: .all(40), child: viewport),
              spacing: 24,
              children: [
                for (final (i, text) in paragraphs.indexed)
                  Text(text, key: ValueKey(i), style: Style(fontSize: 20, lineHeight: 1)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // 整段反向拖选，部分文字正向拖选；两种方向都应按文档序命中。
      final start = caretPoint(tester, paragraph(0), full ? 0 : 2);
      final end = caretPoint(tester, paragraph(2), full ? 5 : 3, after: full);
      await mouseDrag(tester, full ? end : start, full ? start : end);
      final selected = full ? paragraphs.take(3).join('\n') : '里有七八个人\n下一站\n再过三';
      expect(selection.text, selected);

      final point = target(tester.getRect(paragraph(row)));
      final mouse = await tester.createGesture(kind: .mouse, buttons: kSecondaryMouseButton);
      addTearDown(mouse.removePointer);
      await mouse.down(point);
      await tester.pump();
      expect(selection.text, keep ? selected : null, reason: '右键按下');
      await mouse.up();
      await tester.pumpAndSettle();
      expect(selection.text, keep ? selected : null, reason: '右键抬起');
      if (!keep) {
        expect(find.byType(Menu), findsNothing);
        return;
      }
      expect(find.byType(Menu), findsOneWidget);
      await tester.tap(find.elText('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard(), selected);
      expect(find.byType(Menu), findsNothing);
    }, variant: TargetPlatformVariant.only(.windows));
  }

  check('已选文字', 1, (r) => r.centerLeft + Offset(30, 0));
  check('段间空白', 1, (r) => r.topCenter - Offset(0, 12), full: true);
  check('中间段行尾空白', 1, (r) => r.center);
  check('中间段左侧留白', 1, (r) => r.centerLeft - Offset(20, 0));
  check('末段全选后的行尾空白', 2, (r) => r.center, full: true);
  check('末段部分选中后的行尾空白', 2, (r) => r.center, keep: false);
  check('末段上方空白对应已选文字', 2, (r) => r.topLeft + Offset(30, -12));
  check('末段上方空白对应未选文字', 2, (r) => r.topCenter - Offset(0, 12), keep: false);
  check('选区前的文字', 0, (r) => r.centerLeft + Offset(10, 0), keep: false);
  check('选区后的段落', 3, (r) => r.centerLeft + Offset(30, 0), keep: false);
}
