import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const content = SizedBox(height: 36);
  const padding = EdgeInsets.only(top: 24, bottom: 12);
  final region = find.byType(AnnotatedRegion<SystemUiOverlayStyle>);

  Widget page(AppBar bar, {Style? style, Brightness brightness = .light, Widget? body, Style? theme}) => App(
    style: theme,
    child: Directionality(
      textDirection: .ltr,
      child: MediaQuery(
        data: MediaQueryData(padding: padding, viewPadding: padding, platformBrightness: brightness),
        child: Scaffold(style: style, appBar: bar, body: body),
      ),
    ),
  );

  testWidgets('顶栏按内容高度布局，只消费顶部安全区，透明背景沿用页面明暗', (tester) async {
    await tester.pumpWidget(
      page(
        const AppBar(style: .new(), child: content),
        style: const Style(bgColor: Color(0xff181818)),
      ),
    );
    final child = find.byWidget(content);
    expect(tester.getRect(find.byType(AppBar)).height, 60);
    expect(tester.getTopLeft(child).dy, 24);
    expect(MediaQuery.paddingOf(tester.element(child)), const EdgeInsets.only(bottom: 12));
    final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
    expect(overlay.statusBarIconBrightness, Brightness.light);
    expect(overlay.statusBarBrightness, Brightness.dark);

    await tester.pumpWidget(page(const AppBar(ignoreStatusBar: true, child: content)));
    expect(region, findsNothing);
    expect(
      tester.widget<Div>(find.descendant(of: find.byType(AppBar), matching: find.byType(Div)).first).style?.bgColor,
      const Color(0xffffffff),
    );
    expect(tester.getRect(find.byType(AppBar)).height, 36);
    expect(tester.getTopLeft(child).dy, 0);
    expect(MediaQuery.paddingOf(tester.element(child)), padding);
  });

  testWidgets('透明顶栏跟随页面的主题底色，而非系统明暗模式', (tester) async {
    const bar = AppBar(style: .new(), child: content);
    for (final (color, icons) in const <(Color, Brightness)>[(.new(0xff181818), .light), (.new(0xffffffff), .dark)]) {
      await tester.pumpWidget(page(bar, theme: .new(vars: {Tokens.bgColor: color})));
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, icons);
    }
  });

  testWidgets('按半透明顶栏与页面叠加后的颜色决定状态栏图标明暗', (tester) async {
    const bar = AppBar(
      style: Style(bgColor: Color(0x22000000)),
      child: content,
    );
    for (final background in [const Color(0xffffffff), const Color(0xff000000)]) {
      await tester.pumpWidget(page(bar, style: Style(bgColor: background)));
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, background.isDark ? Brightness.light : Brightness.dark);
    }
  });

  testWidgets('状态栏按照遮罩后的实际对比度选图标，iOS 亮度与 Android 图标明暗相反', (tester) async {
    const dark = Color(0xff000000);
    const middle = Color(0xff999999);
    for (final (pageColor, fill, mask, icons) in <(Color, Color, Color?, Brightness)>[
      (dark, middle, null, .dark),
      (dark, const Color(0x99ffffff), null, .dark),
      (dark, middle, const Color(0x80000000), .light),
      (dark, dark, const Color(0x99ffffff), .dark),
      (dark, const Color(0xff757575), null, .light),
      (dark, const Color(0xff767676), null, .dark),
    ]) {
      await tester.pumpWidget(
        page(
          AppBar(
            style: Style(bgColor: fill, iconColor: const Color(0xffffffff)),
            statusBarScrim: mask,
            child: content,
          ),
          style: Style(bgColor: pageColor),
        ),
      );
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, icons, reason: '背景 $fill，遮罩 $mask');
      expect(overlay.statusBarBrightness, icons == .dark ? Brightness.light : Brightness.dark);
      expect(overlay.statusBarColor, const Color(0x00000000));
    }
  });

  testWidgets('遮罩只覆盖状态栏，系统图标按合成色显示，工具栏保留自身配色', (tester) async {
    const scrim = Color(0xdd000000);
    const background = Color(0xffffffff);
    const ink = Color(0xff123456);
    const style = Style(bgColor: background, color: ink, iconSize: 22);
    final mask = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == scrim);
    await tester.pumpWidget(page(const AppBar(style: style, statusBarScrim: scrim, child: content)));
    final context = tester.element(find.byWidget(content));
    final rect = tester.getRect(find.byType(AppBar));
    expect(rect.height, 60);
    expect(tester.getRect(mask), rect.topLeft & Size(rect.width, 24));
    expect(
      tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value.statusBarIconBrightness,
      Brightness.light,
    );
    expect(
      tester.widget<Div>(find.descendant(of: find.byType(AppBar), matching: find.byType(Div)).first).style!.bgColor,
      background,
    );
    expect(Div.of(context).textStyle.color, ink);
    final inherited = context.findAncestorRenderObjectOfType<RenderDiv>()!.committedResolvedStyle.inheritedBox;
    expect(inherited.iconColor, ink);
    expect(inherited.iconSize, 22);

    await tester.pumpWidget(page(const AppBar(style: style, child: content)));
    expect(tester.element(find.byWidget(content)), same(context));
    expect(mask, findsNothing);
    expect(tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value.statusBarIconBrightness, Brightness.dark);

    await tester.pumpWidget(page(const AppBar(ignoreStatusBar: true, statusBarScrim: scrim, child: content)));
    expect(mask, findsNothing);
    expect(region, findsNothing);
  });

  testWidgets('反向列表以视觉顶部为准，取消滚动样式后恢复基础样式', (tester) async {
    final controller = GlobalKey<ScrollState>();
    final body = Scroll(reverse: true, key: controller, children: const [SizedBox(height: 1800)]);
    const normal = Style(bgColor: Color(0xffffffff));
    const under = Style(bgColor: Color(0xff181818));
    Color? background() =>
        tester.widget<Div>(find.descendant(of: find.byType(AppBar), matching: find.byType(Div)).first).style!.bgColor ??
        tester.widget<Scaffold>(find.byType(Scaffold)).style?.bgColor;
    await tester.pumpWidget(
      page(
        const AppBar(scrolledUnderStyle: under, child: content),
        style: normal,
        body: body,
      ),
    );
    final original = tester.element(find.byWidget(content));
    await tester.pumpAndSettle();
    expect(background(), under.bgColor);
    expect(tester.element(find.byWidget(content)), same(original));
    controller.currentState!.jumpTo(controller.currentState!.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(background(), normal.bgColor);
    expect(tester.element(find.byWidget(content)), same(original));
    controller.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    expect(background(), under.bgColor);
    await tester.pumpWidget(
      page(
        const AppBar(child: content),
        style: normal,
        body: body,
      ),
    );
    expect(background(), normal.bgColor);
  });

  testWidgets('工具栏仅为可退出路由生成导航按钮，全屏对话框使用关闭动作', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    const leading = SizedBox.square(dimension: 32);
    Widget buildPage(BuildContext context, {Widget? prefix, bool automatic = true}) => Scaffold(
      style: const .new(),
      appBar: AppBar.buildToolbar(
        style: const .new(height: 56),
        leading: prefix,
        title: '标题',
        automaticallyImplyLeading: automatic,
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        navigatorKey: nav,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: Builder(builder: buildPage),
      ),
    );
    final button = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    expect(button, findsNothing);
    for (final close in [false, true]) {
      nav.currentState!.push(
        PageRouteBuilder<void>(fullscreenDialog: close, pageBuilder: (context, _, _) => buildPage(context)),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(button).child, close ? '×' : '←');
      expect(tester.widget<Div>(button).semantics!.properties.label, isNull);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(nav.currentState!.canPop(), isFalse);
    }
    nav.currentState!.push(PageRouteBuilder<void>(pageBuilder: (context, _, _) => buildPage(context, prefix: leading)));
    await tester.pumpAndSettle();
    expect(find.byWidget(leading), findsOneWidget);
    expect(button, findsNothing);
    nav.currentState!.push(
      PageRouteBuilder<void>(pageBuilder: (context, _, _) => buildPage(context, automatic: false)),
    );
    await tester.pumpAndSettle();
    expect(find.byWidget(leading), findsNothing);
    expect(button, findsNothing);
    nav.currentState!.push(
      PageRouteBuilder<void>(pageBuilder: (context, _, _) => buildPage(context, automatic: false)),
    );
    await tester.pumpAndSettle();
    expect(button, findsNothing);
  });

  testWidgets('局部返回按钮使用顶栏内的配色，阻止默认动作时不退出页面', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    const ink = Color(0xff114488);
    var prevent = true;
    Widget backButton(BuildContext context, {required bool close, required EventHandler<TapEventDetails> onTap}) {
      expect(Div.of(context).textStyle.color, ink);
      return Button(
        child: close ? '关闭对话框' : '返回上页',
        onTap: (event) {
          if (prevent) event.preventDefault();
          onTap(event);
        },
      );
    }

    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const .new(0xffffffff),
          navigatorKey: nav,
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          home: const SizedBox.shrink(),
        ),
      ),
    );
    nav.currentState!.push(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        pageBuilder: (context, _, _) => Scaffold(
          style: const .new(),
          appBar: AppBar.buildToolbar(
            style: const .new(height: 56, color: ink),
            backButtonBuilder: backButton,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(Button);
    expect(tester.widget<Button>(button).child, '关闭对话框');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(nav.currentState!.canPop(), isTrue);
    prevent = false;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(nav.currentState!.canPop(), isFalse);
  });

  testWidgets('按顶栏 style 的明暗变体计算栏高、安全区和状态栏图标明暗', (tester) async {
    const light = Color(0xffffffff);
    const dark = Color(0xff181818);
    const bar = AppBar(
      style: Style(
        height: 44,
        bgColor: light,
        onDark: Style(height: 48, bgColor: dark),
      ),
      child: content,
    );
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(page(bar, brightness: brightness));
      final isDark = brightness == Brightness.dark;
      expect(tester.getSize(find.byType(AppBar)).height, (isDark ? 48 : 44) + 24);
      expect(
        tester.widget<Div>(find.descendant(of: find.byType(AppBar), matching: find.byType(Div)).first).style!.bgColor,
        isDark ? dark : light,
      );
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      expect(overlay.statusBarIconBrightness, isDark ? Brightness.light : Brightness.dark);
      expect(overlay.statusBarBrightness, brightness);
    }
  });
}
