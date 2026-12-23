import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('四个物理方向分别指向对应边的中点，翻转保持所在轴', () {
    for (final (direction, axis, opposite, alignment) in <(AxisDirection, Axis, AxisDirection, Alignment)>[
      (.up, .vertical, .down, .topCenter),
      (.down, .vertical, .up, .bottomCenter),
      (.left, .horizontal, .right, .centerLeft),
      (.right, .horizontal, .left, .centerRight),
    ]) {
      expect(axis.isHorizontal, axis == Axis.horizontal);
      expect(axis.isVertical, axis == Axis.vertical);
      expect(direction.isHorizontal, axis.isHorizontal);
      expect(direction.isVertical, axis.isVertical);
      expect(direction.flipped, opposite);
      expect(direction.toAlignment, alignment);
    }
  });

  test('坐标与尺寸互转保留分量，位移方向只考虑指定轴', () {
    final delta = Offset(-3.5, 8);
    expect(delta.toSize, Size(-3.5, 8));
    expect(delta.toSize.toOffset, delta);
    expect(delta.directionOf(.horizontal), AxisDirection.left);
    expect(delta.directionOf(.vertical), AxisDirection.down);
    expect((-delta).directionOf(.horizontal), AxisDirection.right);
    expect((-delta).directionOf(.vertical), AxisDirection.up);
    expect(Offset.zero.directionOf(.horizontal), AxisDirection.right);
    expect(Offset.zero.directionOf(.vertical), AxisDirection.down);
  });

  test('坐标限制支持偏移、零尺寸和闭合边界', () {
    final rect = Rect.fromLTRB(-10, 5, 20, 25);
    expect(Offset(-20, 40).clampToRect(rect), rect.bottomLeft);
    expect(Offset(30, -2).clampToRect(rect), rect.topRight);
    expect(rect.center.clampToRect(rect), rect.center);
    expect(rect.center.clampToRect(Rect.zero), Offset.zero);
    expect(Offset(-1, 30).clampToSize(Size(10, 20)), Offset(0, 20));
  });

  test('明暗模式互为反向', () {
    expect(Brightness.dark.isDark, isTrue);
    expect(Brightness.dark.isLight, isFalse);
    expect(Brightness.dark.reverse, Brightness.light);
    expect(Brightness.light.isLight, isTrue);
    expect(Brightness.light.isDark, isFalse);
    expect(Brightness.light.reverse, Brightness.dark);
  });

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
