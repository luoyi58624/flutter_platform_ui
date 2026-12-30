import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

void main() {
  // 平台、指针、单行、滚动轴、感应带、激活所需的最小整数位移（鼠标须超过 4）。
  const cases = <(TargetPlatform, PointerDeviceKind, bool, Axis, double, double)>[
    (.windows, .mouse, false, .vertical, 0, 5),
    (.macOS, .mouse, true, .horizontal, 0, 5),
    (.linux, .touch, false, .vertical, 0, 0),
    (.iOS, .touch, true, .horizontal, 20, 20),
    (.android, .mouse, true, .horizontal, 20, 5),
    (.android, .touch, false, .vertical, 100, 100),
    (.android, .mouse, false, .vertical, 20, 5),
    (.iOS, .touch, false, .horizontal, 40, 100),
  ];
  for (final readOnly in [false, true]) {
    final mode = readOnly ? '只读' : '可编辑';
    for (final (platform, kind, singleLine, axis, belt, activation) in cases) {
      final touch = kind == .touch;
      final vertical = axis == .vertical;
      final name = '$mode${singleLine ? '单行' : '多行'} ${kind.name} 拖选，${axis.name} 感应带 $belt';
      testWidgets(name, (tester) async {
        final editor = EditorProbe(
          singleLine: singleLine,
          text: vertical ? List.generate(40, (i) => 'alpha bravo $i').join('\n') : 'alpha bravo ' * 10,
        );
        await tester.pumpWidget(
          ElTestApp(
            home: Center(
              child: SizedBox(
                width: 320,
                height: vertical ? 320 : 20,
                child: editor.editor(
                  readOnly: readOnly,
                  softWrap: vertical,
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
        Offset fromEdge(double distance) => vertical
            ? .new(bounds.left + 32, bounds.bottom - distance)
            : .new(bounds.right - distance, bounds.center.dy);
        double offset() => vertical ? editor.scroll.offset2D.dy : editor.scroll.offset2D.dx;
        final start = activation == 0 ? 3.0 : belt + activation - 2;
        final gesture = await tester.startGesture(fromEdge(start), kind: kind);
        await tester.pump(.new(milliseconds: touch ? 600 : 16));
        expect(offset(), 0, reason: '按下时显露光标不能抢先滚动并取消拖选');

        Future<void> move(double distance, {required bool scrolls}) async {
          final before = offset();
          await gesture.moveTo(fromEdge(distance));
          await tester.pump();
          await tester.pump(.new(milliseconds: 16));
          expect(offset(), scrolls ? greaterThan(before) : equals(before), reason: '距边缘 $distance');
        }

        if (activation > 0) {
          // 两点均已进入感应带，第二点才达到激活距离。
          await move(belt - 1, scrolls: false);
          await move(belt - 2, scrolls: true);
        }
        // 激活后只看边缘距离，退出感应带即停，再次进入即滚。
        await move(belt, scrolls: false);
        await move(belt - 1, scrolls: true);
        await gesture.up();
        final stopped = offset();
        await tester.pump(.new(milliseconds: 32));
        expect(offset(), stopped);
      }, variant: TargetPlatformVariant.only(platform));
    }
  }

  testWidgets('单行框右边缘按下时保持视口，确认单击后才滚动显露光标', (tester) async {
    final editor = EditorProbe(singleLine: true, text: 'a' * 40);
    final field = editor.editor(style: .new(style: .new(fontSize: 20, lineHeight: 1)));
    await tester.pumpWidget(
      ElTestApp(
        home: Center(child: SizedBox(width: 320, child: field)),
      ),
    );
    final bounds = tester.getRect(find.byKey(editor.key));
    final mouse = await tester.startGesture(bounds.centerRight - const .new(3, 0), kind: .mouse);
    await tester.pump();
    expect(editor.scroll.offset2D.dx, 0);
    await mouse.up();
    await tester.pump();
    expect(editor.scroll.offset2D.dx, greaterThan(0));
    expect(editor.caretRectGlobal()!.right, lessThanOrEqualTo(bounds.right));
  }, variant: TargetPlatformVariant.only(.windows));
}
