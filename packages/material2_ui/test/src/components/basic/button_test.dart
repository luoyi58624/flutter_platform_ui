import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import '../../../support/el_test_app.dart';
import '../../../support/host.dart';

void main() {
  testWidgets('两种按钮共享 M2 主题的尺寸和圆角，只有 M2 消费描边', (tester) async {
    const theme = M2ButtonThemeData(height: 48, rounded: 12, iconSize: 22, borderWidth: 3);
    await tester.pumpWidget(
      M2TestHost.build(
        Div(
          style: const .new(vars: {Tokens.button: theme}),
          child: Column(
            mainAxisSize: .min,
            children: [
              const Button(child: '基础').withRipple(),
              const M2Button(variant: .outline, child: '描边'),
            ],
          ),
        ),
      ),
    );
    final buttons = find.byType(Button);
    expect(buttons, findsNWidgets(2));
    final scope = Div.of(tester.element(buttons.first));
    expect(scope.getVar<ButtonThemeData>(Tokens.button), same(theme));
    for (final button in [buttons.first, buttons.last]) {
      expect(tester.getSize(button).height, 48);
      expect(tester.renderObject<RenderDiv>(button).committedResolvedStyle.inheritedBox.iconSize, 22);
    }
    final basic = tester.renderObject<RenderDiv>(buttons.first).committedResolvedStyle.box;
    final brand = tester.renderObject<RenderDiv>(buttons.last).committedResolvedStyle.box;
    expect(basic.borderRadius, BorderRadius.circular(12));
    expect(basic.border, isNull);
    expect(brand.borderRadius, basic.borderRadius);
    expect(brand.border!.borderTop.borderWidth, 3);
  });

  testWidgets('明暗主题的 success 投影和平面按钮在常态、悬停和按下时均保留白色前景', (tester) async {
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '成功');
    for (final brightness in Brightness.values) {
      for (final variant in const <ComponentVariant>[.base, .flat]) {
        await tester.pumpWidget(
          M2TestHost.build(
            M2Button(type: .success, variant: variant, onTap: (_) {}, child: '成功'),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        void check(String phase) {
          final style = tester.renderObject<RenderDiv>(label).committedResolvedStyle;
          expect(style.textStyle.color, M2Colors.white, reason: '$brightness $variant $phase');
          expect(style.inheritedBox.iconColor, M2Colors.white);
          expect(style.vars[Tokens.currentColor], M2Colors.white);
        }

        final button = find.byType(Button);
        final bg = tester.renderObject<RenderDiv>(button).committedResolvedStyle.box.bgColor;
        expect(bg?.toARGB32(), brightness == .light ? 0xff4caf50 : 0xff589477);
        check('常态');
        final center = tester.getCenter(button);
        await mouse.moveTo(center);
        await tester.pumpAndSettle();
        check('悬停');
        await mouse.down(center);
        await tester.pumpAndSettle();
        check('按下');
        await mouse.up();
        await mouse.moveTo(.zero);
        await tester.pumpAndSettle();
        check('松开');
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
    final [plain, block, custom] = tester.widgetList<Button>(hosts).map((button) => button.style!).toList();
    expect(tester.renderObject<RenderDiv>(hosts.first).committedResolvedStyle.box.widthFactor, 1);
    expect(plain.minHeight, 36);
    expect(plain.padding, const EdgeInsets.symmetric(horizontal: 16));
    expect(tester.getSize(hosts.first).height, 36);
    expect(block.minHeight, 44);
    expect(tester.getSize(hosts.at(1)).width, tester.getSize(find.byType(Column)).width);
    expect(custom.width, 120);
    expect(custom.minHeight, 44);
    expect(tester.getSize(hosts.last), const Size(120, 44));
    expect(custom.onHover?.color, const Color(0xff123456));
    expect(custom.onHover?.bgColor, isNull, reason: '扩展不改写按钮自己的悬停样式');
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
