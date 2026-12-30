import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import '../../../support/host.dart';

void main() {
  testWidgets('基础按钮与 M2 共用背景和描边，文字按钮和额外热区不重复着色', (tester) async {
    const theme = ButtonThemeData(
      height: 48,
      rounded: 12,
      iconSize: 22,
      bgColor: .new(0xff243654),
      borderWidth: 3,
      borderColor: .new(0xff713580),
    );
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: const .new(vars: {Tokens.button: theme}),
          child: Column(
            mainAxisSize: .min,
            children: [
              const Button(child: '基础').withRipple(),
              const AndroidButton(variant: .outline, child: '描边'),
              const AndroidButton(variant: .flat, child: '平面'),
              const AndroidButton(variant: .text, child: '文字'),
              const AndroidButton(minTapHeight: 64, child: '加高'),
            ],
          ),
        ),
      ),
    );
    final buttons = find.byType(Button);
    expect(buttons, findsNWidgets(5));
    final context = tester.element(buttons.first);
    final defaults = ComponentProvider.of(context).style.vars![Tokens.button] as ButtonThemeData;
    expect(defaults.bgColor, const Color(0xffeeeeee));
    expect(Div.of(context).getVar<ButtonThemeData>(Tokens.button), defaults.merge(theme));
    for (final button in [buttons.first, buttons.at(1)]) {
      expect(tester.getSize(button).height, 48);
      expect(tester.renderObject<RenderDiv>(button).committedResolvedStyle.inheritedBox.iconSize, 22);
    }
    ResolvedBox box(int i) => tester.renderObject<RenderDiv>(buttons.at(i)).committedResolvedStyle.box;
    final basic = box(0);
    final brand = box(1);
    expect(basic.borderRadius, BorderRadius.circular(12));
    expect(basic.bgColor, theme.bgColor);
    expect(basic.border!.borderTop.borderColor, theme.borderColor);
    expect(basic.border!.borderTop.borderWidth, 3);
    expect(brand.borderRadius, basic.borderRadius);
    expect(brand.border, basic.border);
    expect(brand.bgColor?.a, 0);
    expect(box(2).bgColor, theme.bgColor);
    expect(box(2).border, isNull);
    expect(tester.widget<Button>(buttons.at(2)).style!.color, AndroidColors.white);
    expect(box(3).bgColor?.a, 0);
    expect(box(3).border, isNull);
    expect(tester.getSize(buttons.last).height, 64);
    expect(box(4).bgColor, isNull);
    expect(box(4).border, isNull);
  });

  testWidgets('默认按钮背景独立于容器，禁用配色只由按钮主题的底色派生', (tester) async {
    for (final (mode, bg, fill, inactive, ink) in const <(Brightness, Color?, int, int, int)>[
      (.light, null, 0xffeeeeee, 0xffe0e0e0, 0xffa6a6a6),
      (.dark, null, 0xff414141, 0xff3b3b3b, 0xff8a8a8a),
      (.dark, .new(0xffc8c8c8), 0xffc8c8c8, 0xffbcbcbc, 0xff8c8c8c),
    ]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(
              vars: {
                Tokens.currentBgColor: const Color(0xff303030),
                if (bg != null) Tokens.button: ButtonThemeData(bgColor: bg),
              },
            ),
            child: const Column(
              mainAxisSize: .min,
              children: [
                AndroidButton(child: '默认'),
                AndroidButton(variant: .flat, child: '平面'),
                AndroidButton(type: .success, child: '成功'),
                AndroidButton(
                  type: .primary,
                  disabled: true,
                  style: .new(bgColor: .new(0xff0000ff)),
                  child: '禁用',
                ),
              ],
            ),
          ),
          brightness: mode,
        ),
      );
      await tester.pumpAndSettle();
      final buttons = find.byType(Button);
      for (final button in [buttons.first, buttons.at(1)]) {
        expect(tester.widget<Button>(button).style!.bgColor, Color(fill));
      }
      expect(tester.widget<Button>(buttons.at(2)).style!.bgColor, Div.of(tester.element(buttons.at(2))).success);
      final disabled = tester.renderObject<RenderDiv>(buttons.last).committedResolvedStyle;
      expect(disabled.box.bgColor, Color(inactive));
      expect(disabled.textStyle.color, Color(ink));
    }
  });

  testWidgets('明暗主题的 success 投影和平面按钮在常态、悬停和按下时均保留白色前景', (tester) async {
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '成功');
    for (final brightness in Brightness.values) {
      for (final variant in const <ComponentVariant>[.base, .flat]) {
        await tester.pumpWidget(
          AndroidTestHost.build(
            AndroidButton(type: .success, variant: variant, onTap: (_) {}, child: '成功'),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        void check(String phase) {
          final style = tester.renderObject<RenderDiv>(label).committedResolvedStyle;
          expect(style.textStyle.color, AndroidColors.white, reason: '$brightness $variant $phase');
          expect(style.inheritedBox.iconColor, AndroidColors.white);
          expect(style.vars[Tokens.currentColor], AndroidColors.white);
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
    const inlineButton = AndroidButton(child: '默认');
    const blockButton = AndroidButton(block: true, child: '整行');
    const customButton = AndroidButton(
      block: true,
      style: Style(width: 120, minHeight: 44, onHover: Style(color: Color(0xff123456))),
      child: '自定义',
    );

    await tester.pumpWidget(
      const ComponentProvider(
        components: AndroidComponents(),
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
      AndroidTestHost.build(
        AndroidButton(
          focusNode: focus,
          style: const .new(bgColor: background),
          onTap: (_) {},
          child: '保存',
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
