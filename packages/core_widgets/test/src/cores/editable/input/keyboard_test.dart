import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<EditableState> mount(WidgetTester tester) async {
    final key = GlobalKey<EditableState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: Center(
            child: SizedBox(
              width: 300,
              child: Editable(key: key, autofocus: true, initialText: 'abc'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return key.currentState!;
  }

  testWidgets('编辑器使用主命令键全选和撤销，兼容两种非 Apple 重做组合', (tester) async {
    final state = await mount(tester);
    final apple = defaultTargetPlatform == TargetPlatform.macOS;
    final primary = apple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(primary);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(state.selection.textInside(state.text), 'abc');
    state.replaceRange(0, 3, 'new');
    state.closeHistoryRun();
    state.replaceRange(3, 3, '!');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
    expect(state.text, 'new', reason: '按住撤销键只执行一次');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(state.text, 'new!');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(primary);
    expect(state.text, apple ? 'new' : 'new!');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS}));

  testWidgets('连续导航和删除仍响应重复事件，不受快捷键的防重复规则影响', (tester) async {
    final state = await mount(tester);
    state.setSelection(const TextSelection.collapsed(offset: 0));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    expect(state.selection.extentOffset, 2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
    expect(state.text, 'c');
  });
}
