import 'package:core_widgets/base_widgets.dart' show App, ColorTokenExt, Components, ThemeType, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart' show ColorExt;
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
      vars: {
        #size: 12,
        Tokens.text: Style(color: .new(0xff123456)),
      },
      onDark: Style(vars: {#size: 16}),
    ),
  );
}

class const _CustomComponents() extends _DesktopComponents {
  @override
  FloatingToolbarState createFloatingToolbarState() => _CustomToolbar();
}

class _CustomToolbar extends FloatingToolbarState {
  @override
  Object get moreIcon => const PlatformIcons.mobile().more;
}

void main() {
  testWidgets('核心预设合并局部变量后映射根颜色，明暗层分别生效', (tester) async {
    const ink = Color(0xff345678);
    const darkIcon = Color(0xff456789);
    const child = SizedBox.shrink();
    Components.instance = const _DesktopComponents();
    const provider = App(
      style: Style(
        vars: {Tokens.text: Style(color: ink)},
        onDark: .new(vars: {Tokens.text: Style(iconColor: darkIcon)}),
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
      expect(theme.getVar<Color>(ThemeType.primary), const Color(0xff409eff));
      expect(root.textStyle.color, dark ? const Color(0xfff1f2f3) : ink);
      expect(root.inheritedBox.iconColor, dark ? darkIcon : const Color(0xff242424));
      expect(root.box.bgColor, theme.bgColor);
    }
  });

  testWidgets('四级文本色跟随容器前景和背景，撤销覆盖后恢复主题配色', (tester) async {
    const child = SizedBox.shrink();
    const ink = Color(0xffb2d8ff);
    const paper = Color(0xff142638);
    for (final local in [false, true, false]) {
      await tester.pumpWidget(
        App(
          child: Div(
            style: .new(vars: {if (local) Tokens.currentColor: ink, if (local) Tokens.currentBgColor: paper}),
            child: child,
          ),
        ),
      );
      final vars = Div.of(tester.element(find.byWidget(child)));
      final color = local ? ink : vars.textColor;
      final bg = local ? paper : vars.bgColor;
      expect(vars.primaryTextColor, color.mix(bg, 20));
      expect(vars.secondaryTextColor, color.mix(bg, 40));
      expect(vars.tertiaryTextColor, color.mix(bg, 60));
      expect(vars.quaternaryTextColor, color.mix(bg, 80));
    }
  });

  for (final (fg, bg) in const [(false, false), (true, false), (false, true), (true, true)]) {
    testWidgets('按底色选表后的五种文本色与 TokenExt 一致（覆盖前景：$fg，覆盖背景：$bg）', (tester) async {
      const child = SizedBox.shrink();
      final tree = Div(
        style: const .new(
          vars: {
            Tokens.text: Style(color: .new(0xff345678)),
            Tokens.bgColor: Color(0xfffff9ed),
          },
          onDark: .new(
            vars: {
              Tokens.text: Style(color: .new(0xffc9daff)),
              Tokens.bgColor: Color(0xff201327),
            },
          ),
        ),
        child: Div(
          style: .new(
            vars: {
              if (fg) Tokens.currentColor: const Color(0xffff0000),
              if (bg) Tokens.currentBgColor: const Color(0xff00ff00),
            },
            onDark: .new(
              vars: {
                if (fg) Tokens.currentColor: const Color(0xff88aaff),
                if (bg) Tokens.currentBgColor: const Color(0xff334455),
              },
            ),
          ),
          child: child,
        ),
      );
      Widget page(Brightness mode) => ThemeModeProvider(
        data: .new(brightness: mode),
        child: tree,
      );

      for (final (mode, surface) in const <(Brightness, Color)>[
        (.light, .new(0xffffe9cc)),
        (.dark, .new(0xff123456)),
      ]) {
        // 让页面实际切到目标主题，用原有 getter 取期望值，不在测试里重写混色规则。
        await tester.pumpWidget(page(mode));
        final div = Div.of(tester.element(find.byWidget(child)));
        final expected = [
          div.textColor,
          div.primaryTextColor,
          div.secondaryTextColor,
          div.tertiaryTextColor,
          div.quaternaryTextColor,
        ];
        for (final current in Brightness.values) {
          await tester.pumpWidget(page(current));
          final context = tester.element(find.byWidget(child));
          expect(
            [
              surface.resolveTextColor(context),
              surface.resolvePrimaryTextColor(context),
              surface.resolveSecondaryTextColor(context),
              surface.resolveTertiaryTextColor(context),
              surface.resolveQuaternaryTextColor(context),
            ],
            expected,
            reason: '页面：$current，底色：$mode',
          );
        }
      }
    });
  }

  testWidgets('亮色页面的暗底文本只订阅暗表，只有四级色需要订阅主题底色', (tester) async {
    const surface = Color(0xff123456);
    const first = Color(0xffdceaff), second = Color(0xffccddff);
    const paper = Color(0xff132030), nextPaper = Color(0xff251025);
    final plain = <Color>[], graded = <Color>[];
    final readers = Column(
      children: [
        Builder(
          builder: (context) {
            plain.add(surface.resolveTextColor(context));
            return const SizedBox.shrink();
          },
        ),
        Builder(
          builder: (context) {
            graded.add(surface.resolveSecondaryTextColor(context));
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    Widget page(Color day, Color ink, Color bg) => Directionality(
      textDirection: .ltr,
      child: ThemeModeProvider(
        data: const .new(brightness: .light),
        child: Div(
          style: .new(
            vars: {Tokens.text: Style(color: day)},
            onDark: .new(
              vars: {
                Tokens.text: Style(color: ink),
                Tokens.bgColor: bg,
              },
            ),
          ),
          child: readers,
        ),
      ),
    );
    await tester.pumpWidget(page(const .new(0xff121212), first, paper));
    await tester.pumpWidget(page(const .new(0xff242424), first, paper));
    await tester.pumpWidget(page(const .new(0xff242424), second, paper));
    await tester.pumpWidget(page(const .new(0xff242424), second, nextPaper));
    expect(plain, [first, second]);
    expect(graded, [first.mix(paper, 40), second.mix(paper, 40), second.mix(nextPaper, 40)]);
  });

  testWidgets('只读取已提供的颜色，缺少变量时断言指出对应的键', (tester) async {
    await tester.pumpWidget(
      Div(
        style: const .new(vars: {ThemeType.primary: Color(0xff123456)}),
        child: Builder(
          builder: (context) {
            final theme = Div.of(context);
            expect(theme.primary, const Color(0xff123456));
            expect(
              () => theme.bgColor,
              throwsA(isA<AssertionError>().having((e) => e.message, '键', contains('bgColor'))),
            );
            expect(
              () => theme.warning,
              throwsA(isA<AssertionError>().having((e) => e.message, '键', contains('warning'))),
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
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

  testWidgets('工具栏使用当前设计的图标，定制工具栏可单独替换更多图标', (tester) async {
    const desktop = PlatformIcons.desktop();
    const mobile = PlatformIcons.mobile();
    expect(const Components().icons, same(mobile));
    final original = Components.instance;
    addTearDown(() => Components.instance = original);
    Future<void> mount(Components components) async {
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
                    key: ObjectKey(components),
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
    await mount(const _CustomComponents());
    expect(find.byWidget(mobile.more as Icon), findsOneWidget);
  }, variant: TargetPlatformVariant.only(.android));
}
