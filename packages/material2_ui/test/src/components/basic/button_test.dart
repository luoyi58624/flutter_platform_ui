import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  test('常量按钮保留 Material 外观和基础布局，局部样式优先且只合并一次', () {
    const plain = Button(child: '默认');
    const block = Button(block: true, child: '整行');
    const custom = Button(
      block: true,
      style: Style(width: 120, minHeight: 44, onHover: Style(color: Color(0xff123456))),
      child: '自定义',
    );

    expect(plain.style, same(plain.style));
    expect(plain.style.widthFactor, 1);
    expect(plain.style.minHeight, 36);
    expect(plain.style.padding, const EdgeInsets.symmetric(horizontal: 16));
    expect(block.style.width, '100%');
    expect(custom.style, same(custom.style));
    expect(custom.style.width, 120);
    expect(custom.style.minHeight, 44);
    expect(custom.style.onHover?.color, const Color(0xff123456));
    expect(custom.style.onHover?.bgColor, const Color(0x10000000));
    expect(custom.style.onDisabled?.opacity, .38);
  });
}
