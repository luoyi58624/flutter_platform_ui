import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('十六进制颜色与 toHex 双向匹配，八位格式以透明度开头', () {
    final color = Color(0x80409eff);
    for (final prefix in [true, false]) {
      expect(ColorExt.tryParseHex(color.toHex(hasLeading: prefix, hasAlpha: true)), color);
      expect(ColorExt.tryParseHex(color.toHex(hasLeading: prefix)), Color(0xff409eff));
    }
    expect(ColorExt.tryParseHex('#00aBCDeF'), Color(0x00abcdef));
  });

  test('颜色解析拒绝错误长度、非法字符、符号和空白', () {
    for (final input in [
      '',
      '#abc',
      '1234567',
      '123456789',
      '#zzzzzz',
      '##123456',
      '12#345',
      '+12345',
      '-12345',
      ' 12345',
      '12345 ',
    ]) {
      expect(ColorExt.tryParseHex(input), isNull, reason: input);
    }
  });
}
