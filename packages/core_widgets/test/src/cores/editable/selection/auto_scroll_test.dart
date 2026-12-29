import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

void main() {
  for (final readOnly in [false, true]) {
    final mode = readOnly ? '只读' : '可编辑';
    for (final kind in <PointerDeviceKind>[.mouse, .touch]) {
      final touch = kind == .touch;
      testWidgets('$mode正文的${touch ? '长按' : '鼠标'}拖选按文档选区的距离启停自动滚动', (tester) async {
        final editor = EditorProbe(text: List.generate(40, (i) => 'alpha bravo $i').join('\n'));
        await tester.pumpWidget(
          ElTestApp(
            home: Center(
              child: SizedBox(
                width: 320,
                height: 320,
                child: editor.editor(
                  readOnly: readOnly,
                  style: .new(style: .new(fontSize: 20, lineHeight: 1)),
                  scrollbars: false,
                  enabledSelectionHandles: false,
                  enabledSelectionToolbar: false,
                  enabledMagnifier: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final bounds = tester.getRect(find.byKey(editor.key));
        Offset fromBottom(double distance) => .new(bounds.left + 32, bounds.bottom - distance);
        final gesture = await tester.startGesture(fromBottom(touch ? 190 : 23), kind: kind);
        await tester.pump(.new(milliseconds: touch ? 600 : 16));

        Future<void> move(double distance, {required bool scrolls}) async {
          final before = editor.scroll.offset;
          await gesture.moveTo(fromBottom(distance));
          await tester.pump();
          await tester.pump(.new(milliseconds: 16));
          expect(editor.scroll.offset, scrolls ? greaterThan(before) : equals(before), reason: '距底边 $distance');
        }

        if (touch) {
          // 已进入感应带，但从长按点移动满 100 才能起滚。
          await move(91, scrolls: false);
          await move(90, scrolls: true);
        } else {
          // 鼠标也在感应带内，移动超过 4 才开始拖选。
          await move(19, scrolls: false);
          await move(18, scrolls: true);
        }
        // 激活后只看边缘距离，退出感应带即停，再次进入即滚。
        final belt = touch ? 100.0 : 20.0;
        await move(belt, scrolls: false);
        await move(belt - 1, scrolls: true);
        await gesture.up();
        final stopped = editor.scroll.offset;
        await tester.pump(.new(milliseconds: 32));
        expect(editor.scroll.offset, stopped);
      });
    }
  }
}
