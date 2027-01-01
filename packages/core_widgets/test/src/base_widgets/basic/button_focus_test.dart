import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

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
      App(
        child: ElTestApp(
          home: KeepFocusScope(
            child: Column(
              children: [
                Editable(focusNode: first, autofocus: true, maxLine: 1),
                Editable(focusNode: second, maxLine: 1),
                Button(focusNode: button, onTap: (_) => presses++, child: '插入'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final action = find.byType(Button);
    await tester.tap(action);
    await tester.pump();
    expect(presses, 1);
    expect(first.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byType(Editable).last);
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

  testWidgets('点击同组浮层按钮保持输入焦点，点击区域外仍会失焦', (tester) async {
    final popup = GlobalKey<PopupState>();
    final editor = FocusNode();
    addTearDown(editor.dispose);
    var presses = 0;
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: KeepFocusScope(
              child: Popup(
                key: popup,
                popupBuilder: (context, child) =>
                    TapRegion(groupId: KeepFocusScope.groupOf(context), behavior: .translucent, child: child),
                builder: (_) => Button(onTap: (_) => presses++, child: '插入'),
                child: SizedBox(width: 240, child: Editable(focusNode: editor, autofocus: true, maxLine: 1)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    popup.currentState!.open();
    await tester.pump();
    await tester.tap(find.byType(Button));
    await tester.pump();
    expect(presses, 1);
    expect(editor.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tapAt(Offset(10, 10));
    await tester.pump();
    expect(editor.hasFocus, isFalse);
  });
}
