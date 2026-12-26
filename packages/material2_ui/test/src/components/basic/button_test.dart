import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import '../../../support/el_test_app.dart';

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

  testWidgets('Tab 显示焦点边框而不改底色，指针点击收起边框但保留焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    const background = Color(0xff2861dd);
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Button(
            focusNode: focus,
            style: const Style(bgColor: background),
            onTap: (_) {},
            child: '保存',
          ),
        ),
      ),
    );
    final button = find.byType(Button);
    ResolvedBox box() => tester.renderObject<RenderDiv>(button).committedResolvedStyle.box;
    expect(box().border, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(box().border, isNotNull);
    expect(box().bgColor, background);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(box().border, isNull);
    expect(box().bgColor, background);
  });
}
