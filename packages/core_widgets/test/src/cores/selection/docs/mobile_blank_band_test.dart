import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show TextSelectionHandleType;
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart';

const _top = ValueKey('upper-line');
const _bottom = ValueKey('lower-line');
const _upperText = '一二三四五六七八九十';
const _lowerText = '甲乙丙丁戊己庚辛壬癸';
const _style = Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem');
const _platforms = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

Widget _host(SelectionController controller) => ElTestApp(
  selectionStyle: SelectionProbeControls(),
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: Div(
      style: Style(padding: const EdgeInsets.all(80)),
      child: SelectionArea(
        controller: controller,
        child: const Div(
          style: .new(width: 360, height: 320),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Div(key: _top, style: _style, child: _upperText),
              Div(style: .new(height: 80)),
              Div(key: _bottom, style: _style, child: _lowerText),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('长按拖选在段间及正文外留白中仍按横坐标伸缩', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller));
    final lower = find.byKey(_bottom);
    final touch = await tester.startGesture(caretPoint(tester, lower, 4));
    addTearDown(touch.removePointer);
    await tester.pump(const Duration(milliseconds: 550));
    expect(controller.text, '戊');

    Future<void> move(int offset, double y, String expected) async {
      await touch.moveTo(Offset(caretPoint(tester, lower, offset).dx, y));
      await tester.pump();
      expect(controller.text, expected);
    }

    final lowerRect = tester.getRect(lower);
    await move(8, lowerRect.bottom + 35, _lowerText.substring(4, 9));
    await move(6, lowerRect.bottom + 35, _lowerText.substring(4, 7));
    await move(1, lowerRect.top - 40, _lowerText.substring(1, 5));
    expect(participantRange(tester, find.byKey(_top)), isNull, reason: '留白不会把上一段吸入选区');
    final upperRect = tester.getRect(find.byKey(_top));
    await move(3, upperRect.center.dy, '${_upperText.substring(3)}\n${_lowerText.substring(0, 5)}');
    await move(1, upperRect.bottom + 30, '${_upperText.substring(1)}\n${_lowerText.substring(0, 5)}');
    await touch.up();
    await tester.pump();
    expect(controller.text, '${_upperText.substring(1)}\n${_lowerText.substring(0, 5)}');
  }, variant: _platforms);

  for (final startHandle in [true, false]) {
    testWidgets('${startHandle ? '起点句柄跨行后' : '终点句柄在正文下方'}可在留白中继续横向拖选', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller));
      final lower = find.byKey(_bottom), upper = find.byKey(_top);
      final press = await tester.startGesture(caretPoint(tester, lower, 4));
      addTearDown(press.removePointer);
      await tester.pump(const Duration(milliseconds: 550));
      await press.up();
      await tester.pumpAndSettle();
      expect(controller.text, '戊');

      final root = selectionRoots(tester).single;
      final endpoint = startHandle
          ? root.session.endpointsListenable.value!.start
          : root.session.endpointsListenable.value!.end;
      final handle = find.byKey(
        probeHandleKey(startHandle ? TextSelectionHandleType.left : TextSelectionHandleType.right),
      );
      final finger = tester.getCenter(handle);
      final touch = await tester.startGesture(finger);
      addTearDown(touch.removePointer);
      // 按抓取点到正文端点的相对位置移动，经过真实句柄手势链。
      final grab = finger - endpoint.globalBottom;
      Future<void> move(Finder line, int offset, double y, String expected) async {
        final textPoint = caretPoint(tester, line, offset);
        await touch.moveTo(Offset(textPoint.dx, y) + grab);
        await tester.pump(const Duration(milliseconds: 16));
        expect(controller.text, expected);
      }

      if (startHandle) {
        await move(
          upper,
          6,
          tester.getRect(upper).center.dy,
          '${_upperText.substring(6)}\n${_lowerText.substring(0, 5)}',
        );
        final blankY = tester.getRect(upper).bottom + 30;
        await move(upper, 2, blankY, '${_upperText.substring(2)}\n${_lowerText.substring(0, 5)}');
        await move(upper, 8, blankY, '${_upperText.substring(8)}\n${_lowerText.substring(0, 5)}');
        await move(upper, 10, blankY, '\n${_lowerText.substring(0, 5)}');
        expect(participantRange(tester, upper), const TextRange.collapsed(10));
        expect(
          root.session.endpointsListenable.value!.start.globalPosition.dx,
          closeTo(tester.getRect(upper).right, 1),
        );
      } else {
        await move(lower, 8, tester.getRect(lower).center.dy, _lowerText.substring(4, 8));
        final blankY = tester.getRect(lower).bottom + 30;
        await move(lower, 6, blankY, _lowerText.substring(4, 6));
        await move(lower, 9, blankY, _lowerText.substring(4, 9));
      }
      final selected = controller.text;
      await touch.up();
      await tester.pumpAndSettle();
      expect(controller.text, selected, reason: '在留白中松开保留最后选区');
      expect(root.session.isHandleDragInProgress, isFalse);
    }, variant: _platforms);
  }
}
