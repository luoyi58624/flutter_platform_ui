import 'package:core_widgets/base_widgets.dart' show App, Components, ThemeType, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

class _DesktopComponents extends Components {
  const _DesktopComponents();

  @override
  PlatformIcons get icons => const PlatformIcons.desktop();

  @override
  Style get style => super.style.merge(
    const Style(
      vars: {#size: 12, Tokens.textColor: Color(0xff123456)},
      onDark: Style(vars: {#size: 16}),
    ),
  );
}

void main() {
  testWidgets('核心预设合并局部变量后映射根颜色，明暗层分别生效', (tester) async {
    const ink = Color(0xff345678);
    const darkIcon = Color(0xff456789);
    const child = SizedBox.shrink();
    Components.instance = const _DesktopComponents();
    const provider = App(
      style: Style(
        vars: {Tokens.textColor: ink},
        onDark: Style(vars: {Tokens.iconColor: darkIcon}),
      ),
      child: child,
    );
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: provider,
        ),
      );
      final theme = Div.of(tester.element(find.byWidget(child)));
      final root = tester.renderObject<RenderDiv>(find.byWidget(provider)).committedResolvedStyle;
      final dark = brightness == Brightness.dark;
      expect(theme.getVar<int>(#size), dark ? 16 : 12);
      expect(theme.getVar<Color>(ThemeType.primary), TokenExt.lightColors[ThemeType.primary]);
      expect(root.textStyle.color, dark ? TokenExt.darkColors[Tokens.textColor] : ink);
      expect(root.inheritedBox.iconColor, dark ? darkIcon : TokenExt.lightColors[Tokens.iconColor]);
      expect(root.box.bgColor, theme.bgColor);
    }
  });

  testWidgets('浮层捕获图标预设但不复制 Div 变量，也不重新安装根样式', (tester) async {
    const anchor = SizedBox.shrink();
    const popup = SizedBox(width: 10);
    Components.instance = const _DesktopComponents();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: const Div(
            style: Style(vars: {#size: 24}),
            child: anchor,
          ),
        ),
      ),
    );
    final source = tester.element(find.byWidget(anchor));
    final captured = InheritedTheme.captureAll(source, popup);
    final entry = OverlayEntry(builder: (_) => captured);
    Overlay.of(source).insert(entry);
    await tester.pump();
    final context = tester.element(find.byWidget(popup));
    expect(Components.instance.icons, same(const PlatformIcons.desktop()));
    expect(Div.of(source).getVar<int>(#size), 24);
    expect(Div.maybeOf(context), isNull);
    entry.remove();
    entry.dispose();
  });

  testWidgets('工具栏跟随子树图标，显式图标优先', (tester) async {
    const desktop = PlatformIcons.desktop();
    const mobile = PlatformIcons.mobile();
    expect(const Components().icons, same(mobile));
    Future<void> mount(Components components, {Object? moreIcon}) async {
      Components.instance = components;
      await tester.pumpWidget(
        App(
          child: WidgetsApp(
            color: const Color(0xffffffff),
            builder: (_, _) => Overlay.wrap(
              child: Center(
                child: SizedBox(
                  width: 72,
                  child: FloatingToolbar(
                    moreIcon: moreIcon,
                    items: const [
                      MenuItem(title: '复制'),
                      MenuItem(title: '粘贴'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount(const _DesktopComponents());
    expect(find.byWidget(desktop.more as Icon), findsOneWidget);
    await mount(const Components());
    expect(find.byWidget(mobile.more as Icon), findsOneWidget);
    await mount(const _DesktopComponents(), moreIcon: mobile.more);
    expect(find.byWidget(mobile.more as Icon), findsOneWidget);
  }, variant: TargetPlatformVariant.only(.android));
}
