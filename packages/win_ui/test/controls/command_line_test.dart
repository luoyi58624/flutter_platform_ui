import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  final output = <String>[];
  final key = GlobalKey<InputState>();
  final focus = FocusNode();
  tearDownAll(focus.dispose);
  setUp(output.clear);
  Widget root({int limit = 3, double width = 460}) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (context, _) => ThemeModeProvider(
          data: const ThemeModeData(brightness: .light),
          child: Center(
            child: SizedBox(
              width: width,
              child: WinCommandLine(
                key: key,
                prompt: r'C:\Users\Windows>',
                autofocus: true,
                focusNode: focus,
                historyLimit: limit,
                onCommand: output.add,
                onInterrupt: (s) => output.add('$s^C'),
                complete: (s) => ['alpha', 'alphabet', 'another', 'beta'].where((v) => v.startsWith(s)),
              ),
            ),
          ),
        ),
        home: const SizedBox.shrink(),
      ),
    );
  }

  String text() => key.currentState!.text;
  testWidgets('提交后不掉焦，历史可以往返草稿；重复项、上限和外部禁用立即生效', (t) async {
    await t.pumpWidget(root(limit: 2));
    await t.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pump();
    }

    for (final s in ['最早', '记事本', '记事本', '目录']) {
      t.testTextInput.enterText(s);
      await press(.enter);
      expect(text(), '');
      expect(focus.hasPrimaryFocus, true);
    }
    expect(output, ['最早', '记事本', '记事本', '目录']);
    t.testTextInput.enterText('草稿');
    await press(.arrowUp);
    expect(text(), '目录');
    await press(.arrowUp);
    await press(.arrowUp);
    expect(text(), '记事本');
    await press(.arrowDown);
    await press(.arrowDown);
    expect(text(), '草稿');
    await t.pumpWidget(root(limit: 0, width: 145));
    await t.pumpAndSettle();
    await press(.arrowUp);
    expect(text(), '草稿');
    await press(.escape);
    expect(text(), '');
  });

  testWidgets('补全正反向循环不执行，组字期间确认键不误提交，Ctrl+C 仅中断草稿', (t) async {
    await t.pumpWidget(root());
    await t.pumpAndSettle();
    t.testTextInput.enterText('al');
    await t.sendKeyEvent(.tab);
    await t.pump();
    expect(text(), 'alpha');
    await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(.tab);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.pump();
    expect(text(), 'alphabet');
    expect(output, isEmpty);
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'ni',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await t.pump();
    await t.sendKeyEvent(.enter);
    expect(output, isEmpty);
    t.testTextInput.enterText('你好');
    await t.pump();
    await t.sendKeyDownEvent(.controlLeft);
    await t.sendKeyEvent(.keyC);
    await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
    expect(output, ['你好^C']);
    expect(text(), '');
  });
}
