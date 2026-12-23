import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  testWidgets('区域内点击按钮不打断输入，输入框切换、Tab 和主动失焦仍然有效', (tester) async {
    final first = FocusNode();
    final second = FocusNode();
    final button = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(button.dispose);
    var presses = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: ElKeepFocus(
          child: Column(
            children: [
              ElEditableView(focusNode: first, autofocus: true, maxLine: 1),
              ElEditableView(focusNode: second, maxLine: 1),
              ElButton(focusNode: button, onPressed: () => presses++, child: '插入'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final action = find.byType(ElButton);
    await tester.tap(action);
    await tester.pump();
    expect(presses, 1);
    expect(first.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byType(ElEditableView).last);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(button.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(presses, 2);

    first.requestFocus();
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
    first.unfocus();
    await tester.pump();
    expect(first.hasFocus, isFalse);
    await tester.tap(action, kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(button.hasPrimaryFocus, isTrue);
  });
}
