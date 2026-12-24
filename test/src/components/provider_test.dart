import 'package:base_ui/base_ui.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter_test/flutter_test.dart';

class _Brand extends Components {
  const _Brand();

  @override
  Style get style => super.style.merge(
    const Style(
      vars: {ThemeType.primary: Color(0xff123456), Tokens.textColor: Color(0xff111111)},
      onSelection: Style(color: Color(0xffffffff)),
      onDark: Style(vars: {Tokens.cardColor: Color(0xff555555)}),
    ),
  );
}

void main() {
  testWidgets('maybeOf 区分未安装与显式中性预设，嵌套时订阅最近一层', (tester) async {
    final seen = <Components?>[];
    final reader = Builder(
      builder: (context) {
        seen.add(ComponentProvider.maybeOf(context));
        expect(ComponentProvider.of(context), same(seen.last ?? const Components()));
        return const SizedBox.shrink();
      },
    );
    await tester.pumpWidget(reader);
    for (final preset in const [Components(), _Brand()]) {
      await tester.pumpWidget(
        ComponentProvider(
          components: const _Brand(),
          child: ComponentProvider(components: preset, child: reader),
        ),
      );
    }
    expect(seen, const [null, Components(), _Brand()]);
  });

  testWidgets('合并预设和应用样式后再映射根颜色，暗色与选区按字段覆盖', (tester) async {
    const ink = Color(0xff112233);
    const icon = Color(0xff445566);
    const page = Color(0xff778899);
    const highlight = Color(0xff7788ff);
    const darkPage = Color(0xff111122);
    const darkHighlight = Color(0xff223388);
    late (Color, Color, Color, Color, Color, bool) palette;
    late flutter.TextStyle selection;
    final provider = ComponentProvider(
      components: const _Brand(),
      style: const Style(
        vars: {Tokens.textColor: ink, Tokens.iconColor: icon, Tokens.bgColor: page, Tokens.removeHitPadding: true},
        onSelection: Style(bgColor: highlight),
        onDark: Style(
          vars: {Tokens.bgColor: darkPage},
          onSelection: Style(bgColor: darkHighlight),
        ),
      ),
      child: Builder(
        builder: (context) {
          final theme = Div.of(context);
          palette = (
            theme.textColor,
            theme.iconColor,
            theme.bgColor,
            theme.cardColor,
            theme.primary,
            theme.removeHitPadding,
          );
          selection = theme.selectionStyle;
          return const SizedBox.shrink();
        },
      ),
    );
    Future<ResolvedStyle> show(Brightness brightness) async {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: provider,
        ),
      );
      return tester.renderObject<RenderDiv>(find.byType(ComponentProvider)).committedResolvedStyle;
    }

    final light = await show(.light);
    expect(palette, (ink, icon, page, TokenExt.lightColors[Tokens.cardColor], const Color(0xff123456), true));
    expect((light.inheritedText.color, light.inheritedBox.iconColor, light.box.bgColor), (ink, icon, page));
    expect((selection.backgroundColor, selection.color), (highlight, const Color(0xffffffff)));

    final dark = await show(.dark);
    const lightInk = Color(0xfff1f2f3);
    expect(palette, (lightInk, lightInk, darkPage, const Color(0xff555555), const Color(0xff123456), true));
    expect((dark.inheritedText.color, dark.inheritedBox.iconColor, dark.box.bgColor), (lightInk, lightInk, darkPage));
    expect((selection.backgroundColor, selection.color), (darkHighlight, const Color(0xffffffff)));
  });

  testWidgets('显式颜色只控制根节点绘制，局部容器颜色不污染全局变量', (tester) async {
    const explicit = Color(0xffbb3300);
    const local = Color(0xff336677);
    await tester.pumpWidget(
      ComponentProvider(
        components: const Components(),
        style: const Style(color: explicit, bgColor: explicit, iconColor: explicit),
        child: Div(
          style: const Style(vars: {Tokens.currentColor: local, Tokens.currentBgColor: local}),
          child: Builder(
            builder: (context) {
              final theme = Div.of(context);
              expect(theme.currentColor, local);
              expect(theme.currentBgColor, local);
              expect(theme.textColor, const Color(0xff242424));
              expect(theme.iconColor, const Color(0xff242424));
              expect(theme.bgColor, TokenExt.lightColors[Tokens.bgColor]);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    final root = tester.renderObject<RenderDiv>(find.byType(ComponentProvider)).committedResolvedStyle;
    expect((root.inheritedText.color, root.inheritedBox.iconColor, root.box.bgColor), (explicit, explicit, explicit));
  });

  testWidgets('未安装组件预设时按明暗回退，语义色和局部覆盖仍可用', (tester) async {
    late (Color, Color, Color, Color) palette;
    final child = Div(
      style: const Style(vars: {ThemeType.secondary: Color(0xffabcd00)}),
      child: Builder(
        builder: (context) {
          final theme = Div.of(context);
          palette = (theme.currentColor, theme.currentBgColor, theme.dividerColor, theme.cardColor);
          expect(theme.white, const Color(0xffffffff));
          expect(theme.black, const Color(0xff000000));
          expect(theme.iconColor, theme.textColor);
          expect(theme.removeHitPadding, isFalse);
          expect(theme.primary, const Color(0xff409eff));
          expect(theme.secondary, const Color(0xffabcd00));
          expect(theme.success, const Color(0xff67c23a));
          expect(theme.info, const Color(0xff909399));
          expect(theme.warning, const Color(0xffe6a23c));
          expect(theme.error, const Color(0xfff56c6c));
          expect(theme.getThemeColor(.secondary), theme.secondary);
          return const SizedBox.shrink();
        },
      ),
    );
    await tester.pumpWidget(
      ThemeModeProvider(
        data: const ThemeModeData(brightness: .light),
        child: child,
      ),
    );
    const light = TokenExt.lightColors;
    expect(palette, (
      light[Tokens.textColor],
      light[Tokens.bgColor],
      light[Tokens.dividerColor],
      light[Tokens.cardColor],
    ));
    await tester.pumpWidget(
      ThemeModeProvider(
        data: const ThemeModeData(brightness: .dark),
        child: child,
      ),
    );
    expect(palette, const (Color(0xfff1f2f3), Color(0xff303438), Color(0x24ffffff), Color(0xff3a3e42)));
  });

  testWidgets('只读取主色的组件不订阅其他变量或明暗模式', (tester) async {
    final reads = <Color>[];
    final reader = Builder(
      builder: (context) {
        reads.add(Div.of(context).primary);
        return const SizedBox.shrink();
      },
    );
    Widget scope(Brightness brightness, Color primary) => ThemeModeProvider(
      data: ThemeModeData(brightness: brightness),
      child: ComponentProvider(
        components: const Components(),
        style: Style(vars: {ThemeType.primary: primary}),
        child: reader,
      ),
    );
    const first = Color(0xff123456);
    const second = Color(0xffabcdef);
    await tester.pumpWidget(scope(.light, first));
    await tester.pumpWidget(scope(.dark, first));
    expect(reads, [first]);
    await tester.pumpWidget(scope(.dark, second));
    expect(reads, [first, second]);
  });
}
