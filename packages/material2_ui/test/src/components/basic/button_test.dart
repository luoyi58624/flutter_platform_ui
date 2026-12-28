import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import '../../../support/el_test_app.dart';

void main() {
  testWidgets('两种模式下所有实心语义按钮的文字和图标对比度不低于 4.5', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: ComponentProvider(
            components: const M2Components(),
            child: Directionality(
              textDirection: .ltr,
              child: Column(
                children: [
                  for (final type in ThemeType.values)
                    for (final variant in [ComponentVariant.base, ComponentVariant.flat])
                      M2Button(type: type, variant: variant, child: type.name),
                ],
              ),
            ),
          ),
        ),
      );
      final surfaces = tester.widgetList<Button>(find.byType(Button));
      expect(surfaces, hasLength(ThemeType.values.length * 2));
      for (final control in surfaces) {
        final palette = control.style;
        final ink = palette.color!.computeLuminance() + .05;
        final bg = palette.bgColor!.computeLuminance() + .05;
        expect(ink > bg ? ink / bg : bg / ink, greaterThanOrEqualTo(4.5), reason: '$brightness: ${palette.bgColor}');
        expect(palette.iconColor, palette.color);
      }
    }
  });

  testWidgets('常量按钮保留 Material 外观和基础布局，局部样式优先并决定实际尺寸', (tester) async {
    const inlineButton = M2Button(child: '默认');
    const blockButton = M2Button(block: true, child: '整行');
    const customButton = M2Button(
      block: true,
      style: Style(width: 120, minHeight: 44, onHover: Style(color: Color(0xff123456))),
      child: '自定义',
    );

    await tester.pumpWidget(
      const Material2Root(
        child: Directionality(
          textDirection: .ltr,
          child: Column(children: [inlineButton, blockButton, customButton]),
        ),
      ),
    );
    final hosts = find.byType(Button);
    final [plain, block, custom] = tester.widgetList<Button>(hosts).map((button) => button.style).toList();
    expect(plain.widthFactor, 1);
    expect(plain.minHeight, 36);
    expect(plain.padding, const EdgeInsets.symmetric(horizontal: 16));
    expect(tester.getSize(hosts.first).height, 36);
    expect(block.width, '100%');
    expect(custom.width, 120);
    expect(custom.minHeight, 44);
    expect(tester.getSize(hosts.last), const Size(120, 44));
    expect(custom.onHover?.color, const Color(0xff123456));
    expect(custom.onHover?.bgColor, isNotNull);
    expect(custom.onDisabled?.opacity, 1);
  });

  testWidgets('Tab 显示焦点边框而不改底色，指针点击收起边框但保留焦点', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    const background = Color(0xff2861dd);
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: M2Button(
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
    expect(box().outline, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(box().outline, isNotNull);
    expect(box().bgColor, background);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(box().outline, isNull);
    expect(box().bgColor, background);
  });
}
