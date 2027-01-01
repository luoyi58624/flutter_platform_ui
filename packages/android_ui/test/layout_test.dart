import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show AppBar, BottomTabBar, Scaffold, Tooltip;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemUiOverlayStyle;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

class _NavigationIcons extends AndroidPlatformIcons {
  const _NavigationIcons();

  @override
  IconData get back => Icons.arrow_forward;

  @override
  IconData get close => Icons.clear;
}

void main() {
  Widget page({Widget? bar, Widget? footer, Widget? body, Brightness mode = .light, AppBarThemeData? theme}) {
    Components.instance = const AndroidComponents();
    return MediaQuery(
      data: const MediaQueryData(padding: .only(top: 24, bottom: 20)),
      child: Directionality(
        textDirection: .ltr,
        child: ThemeModeProvider(
          data: ThemeModeData(brightness: mode),
          child: App(
            style: theme == null ? null : Style(vars: {Tokens.appBar: theme}),
            child: Scaffold(appBar: bar, footer: footer, body: body),
          ),
        ),
      ),
    );
  }

  final bar = find.byType(AppBar);
  final surfaceBox = find.descendant(of: bar, matching: find.byType(Div)).first;
  final scrim = find.descendant(
    of: bar,
    matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == const Color(0x33000000)),
  );
  final waves = find.byWidgetPredicate(
    (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
  );
  final items = find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.button == true);

  testWidgets('M2 顶栏提供返回与关闭图标，点击退出当前路由', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    for (final (close, preset, icon) in [
      (false, const AndroidComponents(), Icons.arrow_back),
      (true, const AndroidComponents(), Icons.close),
      (false, const TestIconPreset(_NavigationIcons()), Icons.arrow_forward),
      (true, const TestIconPreset(_NavigationIcons()), Icons.clear),
    ]) {
      Components.instance = preset;
      await tester.pumpWidget(
        App(
          child: WidgetsApp(
            color: const .new(0xffffffff),
            navigatorKey: nav,
            builder: (_, navigator) => navigator!,
            pageRouteBuilder: <T>(settings, builder) =>
                PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
            home: const SizedBox.shrink(),
          ),
        ),
      );
      nav.currentState!.push(
        PageRouteBuilder<void>(
          fullscreenDialog: close,
          pageBuilder: (_, _, _) => const Scaffold(appBar: AppBar.buildToolbar()),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.icon, icon);
      expect(button.tooltip, isNull); // WidgetsApp 未安装 Material 本地化资源。
      expect(find.byType(Tooltip), findsNothing);
      expect((button.icon as IconData).matchTextDirection, !close);
      await tester.tap(items);
      await tester.pumpAndSettle();
      expect(nav.currentState!.canPop(), isFalse);
    }
  });

  testWidgets('基础页面使用 M2 明暗底色，顶栏遮罩不占额外高度', (tester) async {
    for (final mode in Brightness.values) {
      await tester.pumpWidget(
        page(
          bar: const AppBar.buildToolbar(title: '标题'),
          mode: mode,
        ),
      );
      final surface = tester.renderObject<RenderDiv>(find.byType(Scaffold)).committedResolvedStyle.box;
      expect(surface.bgColor, mode == .dark ? const Color(0xff181818) : const Color(0xfff5f5f5));
      final style = tester.widget<Div>(surfaceBox).style!;
      expect(style.bgColor, mode == .dark ? const Color(0xff252525) : const Color(0xff6200ee));
      expect(style.color, const Color(0xffffffff));
      expect(style.boxShadow, AndroidShadow.appBar);
      expect(scrim, findsOneWidget);
      expect(style.gradient, isNull);
      expect(tester.getSize(bar).height, 80);
      expect(tester.getTopLeft(find.byType(NavigationToolbar)).dy, 24);
      expect(tester.widget<NavigationToolbar>(find.byType(NavigationToolbar)).centerMiddle, isFalse);
    }
  });

  testWidgets('顶栏主题按字段合并，局部样式保留上层背景和标题位置', (tester) async {
    const local = AppBar.buildToolbar(
      title: '浅色顶栏',
      style: .new(height: 48, vars: {Tokens.appBar: AndroidAppBarThemeData(elevation: 0)}),
    );
    await tester.pumpWidget(
      page(
        theme: const AndroidAppBarThemeData(
          centerTitle: true,
          style: .new(height: 60, bgColor: .new(0xffffffff)),
          elevation: 2,
          statusBarShadow: false,
        ),
        bar: local,
      ),
    );
    final surface = tester.widget<Div>(surfaceBox).style!;
    expect(local.style!.height, 48);
    expect(surface.bgColor, const Color(0xffffffff));
    expect(surface.color, const Color(0xff000000));
    expect(scrim, findsNothing);
    expect(surface.boxShadow, isNull);
    expect(tester.getSize(bar).height, 72);
    expect(tester.widget<NavigationToolbar>(find.byType(NavigationToolbar)).centerMiddle, isTrue);
    final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(overlay.value.statusBarIconBrightness, Brightness.dark);
    await tester.pumpWidget(page(bar: local));
    expect(tester.widget<NavigationToolbar>(find.byType(NavigationToolbar)).centerMiddle, isFalse);
    expect(tester.widget<Div>(surfaceBox).style!.bgColor, const Color(0xff6200ee));
    await tester.pumpWidget(page(bar: const AppBar.buildToolbar(ignoreStatusBar: true)));
    expect(tester.getSize(bar).height, 56);
    expect(tester.widget<Div>(surfaceBox).style!.gradient, isNull);
    expect(find.byType(AnnotatedRegion<SystemUiOverlayStyle>), findsNothing);
  });

  testWidgets('滚动投影只响应本页纵向列表，关闭后还原', (tester) async {
    final controller = GlobalKey<ScrollState>();
    Widget list() => Scroll(key: controller, children: const [SizedBox(height: 1800)]);
    const appBar = AppBar.buildToolbar();
    const theme = AndroidAppBarThemeData(elevation: 0, scrolledUnderElevation: 2);
    List<Object>? shadows() => tester.widget<Div>(surfaceBox).style!.boxShadow;
    await tester.pumpWidget(page(bar: appBar, theme: theme, body: list()));
    expect(shadows(), isNull);
    controller.currentState!.jumpTo(80);
    await tester.pumpAndSettle();
    expect(shadows(), AndroidShadow.scale(AndroidShadow.appBar, .5));
    controller.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    expect(shadows(), isNull);
    await tester.pumpWidget(
      page(
        bar: appBar,
        theme: theme,
        body: Scaffold(body: list()),
      ),
    );
    controller.currentState!.jumpTo(80);
    await tester.pumpAndSettle();
    expect(shadows(), isNull);
    await tester.pumpWidget(page(bar: appBar, body: list()));
    controller.currentState!.jumpTo(40);
    await tester.pumpAndSettle();
    expect(shadows(), AndroidShadow.appBar);
  });

  testWidgets('图标按钮的热区默认 48，紧凑布局贴合图标，禁用时不激活也不生成波纹', (tester) async {
    var taps = 0;
    const icon = SizedBox.square(dimension: 20);
    Widget button({bool disabled = false}) =>
        IconButton(icon: icon, disabled: disabled, tooltip: '搜索', onTap: (_) => taps++);
    await tester.pumpWidget(page(body: Center(child: button())));
    expect(tester.getSize(items), const Size.square(48));
    expect(tester.getCenter(find.byWidget(icon)), tester.getCenter(items));
    expect(tester.getSemantics(items), isSemantics(tooltip: '搜索', isButton: true, hasTapAction: true));
    final press = await tester.startGesture(tester.getTopLeft(items) + const Offset(1, 1));
    await tester.pump();
    expect(tester.getSize(waves), const Size.square(64));
    expect(tester.getCenter(waves), tester.getCenter(items));
    await press.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.pumpWidget(page(body: Center(child: button(disabled: true))));
    expect(tester.renderObject<RenderDiv>(items).semantics!.properties.onTap, isNull);
    await tester.tap(items, warnIfMissed: false);
    await tester.pump();
    expect(waves, findsNothing);
    expect(taps, 1);
    await tester.pumpWidget(
      page(
        body: Center(
          child: Div(
            style: const .new(vars: {Tokens.removeHitPadding: true}),
            child: button(),
          ),
        ),
      ),
    );
    expect(tester.getSize(items), const Size.square(20));
  });

  testWidgets('图标按钮沿用 M2 提示外观，悬停和长按不误触点击', (tester) async {
    var taps = 0;
    final message = find.byWidgetPredicate((w) => w is Div && w.child == '搜索');
    await tester.pumpWidget(
      page(
        body: const IconButton(icon: Icons.search, tooltip: ''),
      ),
    );
    expect(find.byType(Tooltip), findsNothing);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const .new(0xffffffff),
          builder: (_, child) => child!,
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          home: Center(
            child: IconButton(icon: Icons.search, tooltip: '搜索', onTap: (_) => taps++),
          ),
        ),
      ),
    );
    expect(tester.widget<AndroidTooltip>(find.byType(AndroidTooltip)).message, '搜索');
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, '搜索');
    expect(tooltip.arrow, isFalse);
    expect(tooltip.style?.borderRadius, BorderRadius.circular(4));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(items));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(tester.getSemantics(items), isSemantics(tooltip: '搜索', isButton: true, hasTapAction: true));
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await tester.longPress(items);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(taps, 0);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await tester.tap(items);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('字体图标继承顶栏配色和尺寸，按钮可以单独覆盖图标样式', (tester) async {
    const glyph = IconData(0xe001);
    const color = Color(0xff654321);
    const custom = Color(0xff2468ab);
    await tester.pumpWidget(
      page(
        bar: const AppBar.buildToolbar(
          style: .new(height: 64, iconColor: color, iconSize: 28),
          leading: IconButton(icon: glyph),
          actions: [
            IconButton(
              icon: glyph,
              style: .new(iconColor: custom, iconSize: 20),
            ),
          ],
        ),
      ),
    );
    final icons = find.byType(Icon);
    for (final (i, size, ink) in [(0, 28.0, color), (1, 20.0, custom)]) {
      expect(tester.getSize(items.at(i)), const Size(48, 64));
      expect(tester.getSize(icons.at(i)), Size.square(size));
      final style = tester.renderObject<RenderDiv>(icons.at(i)).committedResolvedStyle;
      expect(style.inheritedBox.iconColor, ink);
    }
  });

  testWidgets('顶栏前后图标按钮只扩展热区，圆形表面和中心波纹与正文一致', (tester) async {
    var taps = 0;
    final button = IconButton(icon: const SizedBox.square(dimension: 24), tooltip: '打开', onTap: (_) => taps++);
    await tester.pumpWidget(
      page(
        bar: AppBar.buildToolbar(title: '标题', leading: button, actions: [button]),
      ),
    );
    // 外层热区也有圆角，图标周围的内层表面不负责派发事件。
    final faces = find.byWidgetPredicate(
      (w) => w is Div && w.event == null && w.style?.borderRadius == BorderRadius.circular(24),
    );
    expect(items, findsNWidgets(2));
    expect(faces, findsNWidgets(2));
    await tester.tapAt(const Offset(100, 48));
    await tester.pump();
    expect(waves, findsNothing);
    for (var i = 0; i < 2; i++) {
      final rect = tester.getRect(items.at(i));
      expect(rect.size, const Size(48, 56));
      expect(tester.getSize(faces.at(i)), const Size.square(48));
      final press = await tester.startGesture(rect.topLeft + const Offset(3, 2));
      await tester.pump();
      expect(tester.getSize(waves), const Size.square(64));
      expect(tester.getCenter(waves), rect.center);
      await press.up();
      await tester.pumpAndSettle();
    }
    expect(taps, 2);
  });

  testWidgets('底栏整项从中心播放波纹，选中切换保留波纹，禁用和安全区不响应', (tester) async {
    final changes = <int>[];
    Widget footer(int index) => BottomTabBar(
      selectedIndex: index,
      onChanged: changes.add,
      children: const [
        BottomTabBarItem(icon: null, label: '首页'),
        BottomTabBarItem(icon: null, label: '设置'),
        BottomTabBarItem(icon: null, label: '禁用', enabled: false),
      ],
    );
    await tester.pumpWidget(page(footer: footer(0)));
    final bottom = find.byType(BottomTabBar);
    expect(tester.getSize(bottom).height, 76);
    expect(
      tester.widget<Div>(find.descendant(of: bottom, matching: find.byType(Div)).first).style?.boxShadow,
      AndroidShadow.bottomTabBar,
    );
    expect(tester.widget<Column>(find.descendant(of: items.first, matching: find.byType(Column)).first).spacing, 1);
    expect(tester.widgetList<Div>(items).map((item) => item.style?.clipBehavior), everyElement(Clip.none));
    expect(tester.getSemantics(items.first), isSemantics(label: '首页', isSelected: true, hasTapAction: true));
    final rect = tester.getRect(items.at(1));
    final press = await tester.startGesture(rect.topLeft + const Offset(4, 6));
    await tester.pump();
    expect(waves, findsOneWidget);
    expect(tester.getCenter(waves), rect.center);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getRect(waves).width, greaterThan(rect.width));
    final wave = tester.element(waves);
    await press.up();
    await tester.pumpWidget(page(footer: footer(1)));
    expect(tester.element(waves), same(wave));
    expect(tester.widget<Div>(items.at(1)).selected, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(items.last);
    await tester.tapAt(rect.bottomCenter + const Offset(0, 10));
    await tester.pump();
    expect(waves, findsNothing);
    expect(changes, [1]);
  });

  testWidgets('底栏使用当前主色同步选中文字和图标，RTL、放大字体与暗色切换不丢失选中项', (tester) async {
    const primary = Color(0xff5382c1);
    const selectedIcon = IconData(0xe001);
    const icon = IconData(0xe002);
    for (final mode in Brightness.values) {
      await tester.pumpWidget(
        page(
          mode: mode,
          footer: Directionality(
            textDirection: .rtl,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Div(
                style: const .new(vars: {ThemeType.primary: primary}),
                child: BottomTabBar(
                  selectedIndex: 1,
                  onChanged: (_) {},
                  children: const [
                    BottomTabBarItem(icon: icon, label: '首页'),
                    BottomTabBarItem(icon: icon, selectedIcon: selectedIcon, label: '已收藏'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getCenter(items.first).dx, greaterThan(tester.getCenter(items.last).dx));
      final selected = tester.widget<Div>(items.last);
      expect(selected.style?.color, primary);
      expect(selected.style?.iconColor, primary);
      expect(tester.widget<Div>(items.first).style?.color, isNot(primary));
      final glyph = find.byWidgetPredicate((w) => w is Div && w.child == selectedIcon);
      expect(glyph, findsOneWidget);
      expect(tester.getSize(glyph), const Size.square(24));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('键盘空格按下显示波纹，释放只触发一次', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      AndroidTestHost.build(
        Scaffold(
          footer: BottomTabBar(
            selectedIndex: 0,
            onChanged: changes.add,
            children: const [BottomTabBarItem(icon: null, label: '首页')],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(waves, findsOneWidget);
    expect(changes, isEmpty);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, [0]);
    expect(waves, findsNothing);
  });
}
