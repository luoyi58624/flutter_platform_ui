import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/calculator.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  Future<void> setup(WidgetTester t, {bool narrow = false, bool science = false}) async {
    d = DeskHarness(t, CalculatorApp.open, dark: narrow);
    await d.mount(size: narrow ? const Size(320, 346) : const Size(1020, 780), scale: narrow ? 2 : 1);
    d.session.launch(.calculator, page: science ? 'scientific' : null);
    await d.settle();
  }

  Future<void> key(String value) => d.click(d.key('calc-$value'));
  String text() => d.t.widget<Text>(d.key('calc-output')).data as String;
  testWidgets('鼠标输入接续键盘，记忆和历史窗格在缩放时共享，恢复计算不会重复执行', (t) async {
    await setup(t);
    await key('1');
    await d.press(.digit2);
    await d.press(.numpadMultiply);
    await key('5');
    await d.press(.enter);
    expect(text(), '60');
    await key('command-MS');
    await d.save('calc-standard');
    await key('history');
    expect(d.key('calc-row-0'), findsOne);
    await d.save('calc-history');
    await key('memory-tab');
    await key('memory-M+-0');
    await key('row-0');
    expect(text(), '120');
    expect(d.key('calc-row-0'), findsNothing);
    d.window.setBounds(const Rect.fromLTWH(62, 30, 832, 668));
    await d.settle();
    await key('history-tab');
    await key('row-0');
    expect(text(), '60');
    await key('clear-records');
    expect(DeskLabels.text('尚无历史记录。'), findsOne);
    await key('memory-tab');
    expect(d.key('calc-row-0'), findsOne);
    await key('clear-records');
    expect(DeskLabels.text('内存中没有保存任何内容。'), findsOne);
  });

  testWidgets('科学模式对照七行键盘、二阶函数和嵌套括号，错误后重新输入', (t) async {
    await setup(t, science: true);
    d.window.setBounds(const Rect.fromLTWH(62, 30, 832, 668));
    await d.settle();
    expect(DeskLabels.text('科学'), findsOne);
    await d.save('calc-scientific');
    await key('2nd');
    await key('2');
    await key('x³');
    expect(text(), '8');
    await key('C');
    await key('(');
    await key('2');
    await key('+');
    await key('3');
    await key(')');
    await key('×');
    await key('5');
    await key('=');
    expect(text(), '25');
    await d.save('calc-scientific-result');
    await key('÷');
    await key('0');
    await key('=');
    expect(text(), '除数不能为零');
    await d.press(.digit1, alt: true);
    expect(DeskLabels.text('标准'), findsOne);
    expect(text(), '0');
    await d.press(.digit8);
    expect(text(), '8');
  });

  testWidgets('深色两倍文字小窗仍能使用科学键、切换记录和关闭抽屉', (t) async {
    await setup(t, narrow: true, science: true);
    await key('π');
    await key('×');
    await key('2');
    await key('=');
    expect(text(), startsWith('6.28'));
    await d.save('calc-small');
    await key('history');
    await d.save('calc-history-small');
    await d.press(.escape);
    expect(d.key('calc-row-0'), findsNothing);
    await key('modes');
    await d.save('calc-menu-small');
    await d.press(.escape);
    expect(text(), startsWith('6.28'));
  });
}
