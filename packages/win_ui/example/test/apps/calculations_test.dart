import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/calculations.dart';

void main() {
  late DeskCalculator calc;
  setUp(() => calc = DeskCalculator());
  tearDown(() => calc.dispose());
  String keys(String input) {
    for (final k in input.split(' ')) {
      calc.press(k);
    }
    return calc.display;
  }

  test('标准连续计算、新操作、清除、重复等号和运算符替换', () {
    expect(keys('2 + 3 × 4 ='), '20');
    expect(keys('='), '80');
    expect(keys('8 + − 3 ='), '5');
    expect(keys('7 + ='), '14');
    expect(keys('9 + 3 CE 6 ='), '15');
    expect(keys('4 + 2 × C 3 ÷ 2 ='), '1.5');
    expect(calc.history.first.expression, '3 ÷ 2 =');
    expect(keys('0 . 1 + 0 . 2 ='), '0.3');
  });
  test('小数点保留、千分位不影响计算、百分比按上一个操作数计算', () {
    expect(keys('1 2 3 4 5 6 . 0'), '123456.0');
    expect(DeskCalculator.grouped(calc.display), '123,456.0');
    expect(keys('C . 0 . 1 2 ⌫'), '0.01');
    expect(keys('C 2 0 0 + 1 0 % ='), '220');
    expect(keys('2 0 0 × 1 5 % ='), '30');
    expect(keys('5 ± + 7 ='), '2');
    expect(keys('3 . 2 exp ± 3 ='), '3.2e-3');
    expect(calc.value, .0032);
    expect(keys('⌫ ⌫'), '3.2');
  });
  test('科学运算优先级、隐式乘法、右结合和嵌套括号', () {
    calc.switchMode(true);
    expect(keys('2 + 3 × 4 ='), '14');
    expect(keys('2 xʸ 3 xʸ 2 ='), '512');
    expect(keys('2 ( 3 + 4 ) ='), '14');
    expect(keys('2 × ( 1 + ( 2 + 3 ) × 4 ='), '42');
    expect(calc.depth, 0);
    expect(keys('2 7 ʸ√x 3 ='), '3');
    expect(keys('9 0 sin ='), '1');
    expect(keys('3 0 sin ='), '0.5');
    expect(keys('1 8 0 cos ='), '-1');
    expect(keys('5 n! ='), '120');
    expect(keys('9 mod 4 ='), '1');
  });
  test('记忆独立、清除历史、召回作为第二操作数、错误恢复和输入校验', () {
    keys('1 2 MS 4 MS');
    expect(calc.memory, [4, 12]);
    keys('2 M+');
    expect(calc.memory, [6, 12]);
    keys('3 ×');
    calc.press('MR', index: 1);
    expect(keys('='), '36');
    expect(keys('5 ÷ 0 ='), '除数不能为零');
    expect(keys('5 ± √x'), '输入无效');
    expect(keys('C 0 ÷ 0 ='), '结果未定义');
    expect(keys('C 1 7 1 n!'), '溢出');
    expect(keys('C'), '0');
    expect(calc.paste('3 × 9'), false);
    expect(calc.paste('3,9,3'), false);
    expect(calc.paste('1e400'), false);
    expect(calc.paste('−1,000.25'), true);
    expect(calc.value, -1000.25);
    calc.recall(calc.history.single);
    expect(calc.display, '36');
    calc.clearHistory();
    expect(calc.memory, [6, 12]);
    expect(calc.history, isEmpty);
    keys('MC');
    expect(calc.memory, isEmpty);
  });
}
