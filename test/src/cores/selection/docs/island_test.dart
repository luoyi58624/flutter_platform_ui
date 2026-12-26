// 选区岛（嵌套选区作用域）行为锁——对齐浏览器 <input> 分工：
// - 内不出岛：岛内起手（鼠标拖拽 / 触摸长按）外层选区 down 即弃权，不 arm；
// - 外可进岛：岛内文本仍是外层参与者，从岛外扫进来照常选中/复制；
// - 点击成立后清外层已有选区；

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

Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(Offset.lerp(from, to, 0.5)!);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
  await gesture.removePointer();
}

void main() {
  const keyA = Key('text-a');
  const keyM = Key('island-text');
  const keyB = Key('text-b');

  Widget host(SelectionController controller) {
    return _app(
      DocsSelection(
        controller: controller,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Div(key: keyA, child: 'alpha alpha alpha'),
            SelectionIsland(
              child: Div(key: keyM, child: 'middle middle'),
            ),
            Div(key: keyB, child: 'beta beta beta'),
          ],
        ),
      ),
    );
  }

  testWidgets('内不出岛：鼠标拖拽起手在岛内，外层选区不 arm', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(host(controller));

    final mid = tester.getCenter(find.byKey(keyM));
    await _mouseDrag(tester, mid + const Offset(-30, 0), mid + const Offset(40, 0));

    expect(controller.text, isNull, reason: '岛内起手的拖拽外层必须完全弃权');
  });

  testWidgets('内不出岛：触摸长按在岛内不进入选中', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(host(controller));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
    addTearDown(gesture.removePointer);
    await gesture.down(tester.getCenter(find.byKey(keyM)));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.up();
    await tester.pump();

    expect(controller.text, isNull, reason: '岛内长按外层不得 arm');
  });

  testWidgets('外可进岛：从岛外扫过岛，外层选区包含岛内文本', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(host(controller));

    final start = tester.getTopLeft(find.byKey(keyA)) + const Offset(4, 6);
    final end = tester.getBottomRight(find.byKey(keyB)) - const Offset(4, 6);
    await _mouseDrag(tester, start, end);

    final text = controller.text ?? '';
    expect(text, contains('alpha'));
    expect(text, contains('middle'), reason: '岛内文本仍是外层参与者，扫进来照常选中');
    expect(text, contains('beta'));
  });

  testWidgets('岛内按下和取消保留外层选区，点击成立后清除', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(host(controller));

    final start = tester.getTopLeft(find.byKey(keyA)) + const Offset(4, 6);
    final endA = tester.getBottomRight(find.byKey(keyA)) - const Offset(4, 6);
    await _mouseDrag(tester, start, endA);
    expect(controller.text ?? '', contains('alpha'), reason: '先建立外层选区');

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final point = tester.getCenter(find.byKey(keyM));
    final selected = controller.text;
    await gesture.down(point);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, selected);
    await gesture.cancel();
    await tester.pump();
    expect(controller.text, selected);

    await gesture.down(point);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump();
    await gesture.removePointer();

    expect(controller.text, isNull, reason: '确认点击才清除选区');
  });
}
