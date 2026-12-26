import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as flutter show Positioned, Stack;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final nativeStack in [false, true]) {
    testWidgets('层叠子盒同起点时，越出底边选择正文末端：原生 Stack=$nativeStack', (tester) async {
      final controller = SelectionController();
      addTearDown(() async {
        await tester.pumpWidget(Div(style: Style(width: 0, height: 0)));
        controller.dispose();
      });
      final children = <Widget>[
        flutter.Positioned(left: 0, right: 0, top: 0, height: 56, child: Div(child: '导航文字')),
        flutter.Positioned.fill(
          child: Div(
            style: Style(padding: EdgeInsets.only(top: 80)),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Div(child: '起点之前'),
                Div(key: ValueKey('anchor'), child: '拖选起点'),
                Spacer(),
                Div(child: '正文末尾'),
              ],
            ),
          ),
        ),
      ];
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: DocsSelection(
            controller: controller,
            child: nativeStack ? flutter.Stack(children: children) : Stack(children: children),
          ),
        ),
      );
      final start = tester.getCenter(find.byKey(ValueKey('anchor')));
      final gesture = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
      for (final point in [Offset(300, 599), Offset(300, 600), Offset(300, 700), Offset(300, 599)]) {
        await gesture.moveTo(point);
        await tester.pump();
        expect(controller.text, contains('正文末尾'));
        expect(controller.text, isNot(contains('导航文字')));
        expect(controller.text, isNot(contains('起点之前')));
      }
      await gesture.up();
    });
  }
}
