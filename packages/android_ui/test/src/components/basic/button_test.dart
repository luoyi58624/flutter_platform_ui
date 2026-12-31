import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import '../../../support/host.dart';

void main() {
  final surfaces = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
  testWidgets('公共按钮使用 M2 默认外观，文字按钮透明，显式高度不丢失底色', (tester) async {
    const theme = ButtonThemeData(
      minWidth: 96,
      minHeight: 48,
      rounded: 12,
      fontWeight: .w700,
      iconSize: 22,
      bgColor: .new(0xff243654),
      borderWidth: 3,
      borderColor: .new(0xff713580),
      padding: .symmetric(horizontal: 20),
    );
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: const .new(vars: {Tokens.button: theme}),
          child: Column(
            mainAxisSize: .min,
            children: [
              const Button(child: '基础'),
              const Button(variant: .outline, child: '描边'),
              const Button(variant: .flat, child: '平面'),
              const Button(variant: .text, child: '文字'),
              const Button(style: .new(minHeight: 64), child: '加高'),
            ],
          ),
        ),
      ),
    );
    final buttons = surfaces;
    expect(buttons, findsNWidgets(5));
    final context = tester.element(buttons.first);
    final defaults = Components.instance.style.vars![Tokens.button] as ButtonThemeData;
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
    expect(basic.border, isNull);
    final style = tester.widget<Div>(buttons.first).style!;
    expect(style.padding, theme.padding);
    expect(style.fontWeight, theme.fontWeight);
    expect(style.minWidth, theme.minWidth);
    expect(style.clipBehavior, Clip.antiAlias);
    expect(brand.border!.borderTop.borderColor, theme.borderColor);
    expect(brand.border!.borderTop.borderWidth, 3);
    expect(brand.borderRadius, basic.borderRadius);
    expect(brand.bgColor?.a, 0);
    expect(box(2).bgColor, theme.bgColor);
    expect(box(2).border, isNull);
    expect(tester.widget<Div>(buttons.at(2)).style!.color, AndroidColors.white);
    expect(box(3).bgColor?.a, 0);
    expect(box(3).border, isNull);
    expect(tester.getSize(buttons.last).height, 64);
    expect(box(4).bgColor, theme.bgColor);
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
                Button(child: '默认'),
                Button(variant: .flat, child: '平面'),
                Button(type: .success, child: '成功'),
                Button(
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
      final buttons = surfaces;
      for (final button in [buttons.first, buttons.at(1)]) {
        expect(tester.widget<Div>(button).style!.bgColor, Color(fill));
      }
      expect(tester.widget<Div>(buttons.at(2)).style!.bgColor, Div.of(tester.element(buttons.at(2))).success);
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
            Button(type: .success, variant: variant, onTap: (_) {}, child: '成功'),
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

        final button = surfaces;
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
    const inlineButton = Button(child: '默认');
    const blockButton = Button(block: true, child: '整行');
    const customButton = Button(
      block: true,
      style: Style(width: 120, minHeight: 44, onHover: Style(color: Color(0xff123456))),
      child: '自定义',
    );

    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      const App(
        child: Directionality(
          textDirection: .ltr,
          child: Column(children: [inlineButton, blockButton, customButton]),
        ),
      ),
    );
    final hosts = surfaces;
    final [plain, block, custom] = tester.widgetList<Div>(hosts).map((button) => button.style!).toList();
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
        Button(
          focusNode: focus,
          style: const .new(bgColor: background),
          onTap: (_) {},
          child: '保存',
        ),
      ),
    );
    final button = surfaces;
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
