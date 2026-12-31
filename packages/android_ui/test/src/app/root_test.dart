import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextStyle;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  test('白色、黑色和透明色是不依赖主题的常量', () {
    expect(const [white, black, transparent], const [Color(0xffffffff), Color(0xff000000), Color(0x00000000)]);
  });

  testWidgets('局部 Div 只覆盖主色，沿用入口的 M2 预设', (tester) async {
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        style: const .new(vars: {ThemeType.primary: Color(0xff123456)}),
        child: Div(
          style: const .new(vars: {ThemeType.primary: Color(0xff654321)}),
          child: Builder(
            builder: (context) {
              expect(Components.instance, same(const AndroidComponents()));
              expect(Div.of(context).primary, const Color(0xff654321));
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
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
    Components.instance = const AndroidComponents();
    final provider = App(
      style: const .new(
        vars: {
          ThemeType.primary: Color(0xff123456),
          Tokens.text: Style(color: ink, iconColor: icon),
          Tokens.bgColor: page,
          Tokens.removeHitPadding: true,
        },
        onSelection: .new(color: .new(0xffffffff), bgColor: highlight),
        onDark: .new(
          vars: {Tokens.cardColor: Color(0xff555555), Tokens.bgColor: darkPage},
          onSelection: .new(bgColor: darkHighlight),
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
      return tester.renderObject<RenderDiv>(find.byWidget(provider)).committedResolvedStyle;
    }

    final light = await show(.light);
    expect(palette, (
      ink,
      icon,
      page,
      const AndroidComponents().style.vars![Tokens.cardColor],
      const Color(0xff123456),
      true,
    ));
    expect((light.textStyle.color, light.inheritedBox.iconColor, light.box.bgColor), (ink, icon, page));
    expect((selection.backgroundColor, selection.color), (highlight, const Color(0xffffffff)));

    final dark = await show(.dark);
    const lightInk = Color(0xfff5f5f5);
    expect(palette, (
      lightInk,
      const Color(0xfff1f2f3),
      darkPage,
      const Color(0xff555555),
      const AndroidComponents().style.onDark!.vars![ThemeType.primary],
      true,
    ));
    expect(
      (dark.textStyle.color, dark.inheritedBox.iconColor, dark.box.bgColor),
      (lightInk, const Color(0xfff1f2f3), darkPage),
    );
    expect((selection.backgroundColor, selection.color), (darkHighlight, const Color(0xffffffff)));
  });

  testWidgets('显式颜色只控制根节点绘制，局部容器颜色不污染全局变量', (tester) async {
    const explicit = Color(0xffbb3300);
    const local = Color(0xff336677);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        style: const .new(color: explicit, bgColor: explicit, iconColor: explicit),
        child: Div(
          style: const .new(vars: {Tokens.currentColor: local, Tokens.currentBgColor: local}),
          child: Builder(
            builder: (context) {
              final theme = Div.of(context);
              expect(theme.currentColor, local);
              expect(theme.currentBgColor, local);
              expect(theme.textColor, const Color(0xff242424));
              expect(theme.iconColor, const Color(0xff242424));
              expect(theme.bgColor, const AndroidComponents().style.vars![Tokens.bgColor]);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    final root = tester.renderObject<RenderDiv>(find.byType(App)).committedResolvedStyle;
    expect((root.textStyle.color, root.inheritedBox.iconColor, root.box.bgColor), (explicit, explicit, explicit));
  });

  testWidgets('基础 App 提供明暗颜色和语义色，局部变量仍可覆盖', (tester) async {
    Components.instance = const .new();
    late (Color, Color, Color, Color) palette;
    final child = Div(
      style: const Style(vars: {ThemeType.secondary: Color(0xffabcd00)}),
      child: Builder(
        builder: (context) {
          final theme = Div.of(context);
          palette = (theme.currentColor, theme.currentBgColor, theme.dividerColor, theme.cardColor);
          expect(theme.iconColor, theme.textColor);
          expect(theme.removeHitPadding, isFalse);
          expect(theme.primary, const Color(0xff409eff));
          expect(theme.secondary, const Color(0xffabcd00));
          expect(theme.success, const Color(0xff67c23a));
          expect(theme.info, const Color(0xff909399));
          expect(theme.warning, const Color(0xffe6a23c));
          expect(theme.error, const Color(0xfff56c6c));
          expect(theme.getColor(ThemeType.secondary), theme.secondary);
          return const SizedBox.shrink();
        },
      ),
    );
    await tester.pumpWidget(
      ThemeModeProvider(
        data: const ThemeModeData(brightness: .light),
        child: App(child: child),
      ),
    );
    final page = const Components().style.vars![Tokens.bgColor];
    expect(palette, (const Color(0xff242424), page, const Color(0x18000000), const Color(0xffffffff)));
    await tester.pumpWidget(
      ThemeModeProvider(
        data: const ThemeModeData(brightness: .dark),
        child: App(child: child),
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
    Widget scope(Brightness brightness, Color primary) {
      Components.instance = const AndroidComponents();
      return ThemeModeProvider(
        data: ThemeModeData(brightness: brightness),
        child: App(
          style: .new(
            vars: {ThemeType.primary: primary},
            onDark: .new(vars: {ThemeType.primary: primary}),
          ),
          child: reader,
        ),
      );
    }

    const first = Color(0xff123456);
    const second = Color(0xffabcdef);
    await tester.pumpWidget(scope(.light, first));
    await tester.pumpWidget(scope(.dark, first));
    expect(reads, [first]);
    await tester.pumpWidget(scope(.dark, second));
    expect(reads, [first, second]);
  });
}
