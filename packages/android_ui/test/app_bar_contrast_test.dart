import 'dart:ui' as ui;

import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  const key = ValueKey('appbar-pixels');
  const glyph = Icon.svg('<svg viewBox="0 0 24 24"><path fill="currentColor" d="M6 6h12v12H6z"/></svg>');
  final action = find.byType(IconButton).first;
  final disabled = find.byType(IconButton).last;
  final windows = TargetPlatformVariant({TargetPlatform.windows});

  Widget scene({
    Brightness mode = .light,
    Color? page,
    Color? brand,
    Style? inherited,
    AndroidIconButtonThemeData? buttonTheme,
    Style? bar,
    Style? button,
    ThemeType? type,
    bool loading = false,
    VoidCallback? onTap,
  }) => AndroidTestHost.build(
    RepaintBoundary(
      key: key,
      child: SizedBox(
        width: 320,
        height: 112,
        child: Div(
          style: .new(
            vars: {
              ThemeType.primary: ?brand,
              if (inherited != null) Tokens.appBar: AppBarThemeData(style: inherited),
              Tokens.iconButton: ?buttonTheme,
            },
          ),
          child: Scaffold(
            style: .new(bgColor: page),
            appBar: AndroidAppBar(
              themeData: .new(style: bar, elevation: 0),
              ignoreStatusBar: true,
              title: '收件箱',
              actions: [
                IconButton(icon: glyph, type: type, loading: loading, style: button, onTap: (_) => onTap?.call()),
                IconButton(icon: glyph, disabled: true, onTap: (_) => fail('禁用按钮不能执行')),
              ],
            ),
          ),
        ),
      ),
    ),
    brightness: mode,
  );

  double ratio(Color a, Color b) {
    final x = a.computeLuminance() + .05;
    final y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  // 用 currentColor 矢量方块的实色中心测图标，避开不同系统图标字体的字形和抗锯齿差异。
  Future<Color Function(int, int)> sample(WidgetTester t, Finder target) async {
    final node = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final center = node.globalToLocal(t.getCenter(target));
    return (await t.runAsync(() async {
      final image = await node.toImage();
      try {
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final width = image.width;
        return (int x, int y) {
          final i = ((center.dy.floor() + y) * width + center.dx.floor() + x) * 4;
          return Color.fromARGB(255, pixels.getUint8(i), pixels.getUint8(i + 1), pixels.getUint8(i + 2));
        };
      } finally {
        image.dispose();
      }
    }))!;
  }

  testWidgets('标题与图标继承顶栏真实合成底色，半透明主色叠在自定义页面上', (t) async {
    final failures = <String>[];
    for (final (mode, page, primary, override) in <(Brightness, Color?, Color?, Color?)>[
      (.light, null, null, null),
      (.dark, null, null, null),
      (.light, null, const Color(0xff999999), null),
      (.light, const Color(0xff101010), const Color(0x44ffffff), null),
      (.dark, const Color(0xfffafafa), null, const Color(0x44000000)),
      (.dark, const Color(0xff141414), null, const Color(0x88ffffff)),
    ]) {
      await t.pumpWidget(
        scene(
          mode: mode,
          page: page,
          brand: primary,
          inherited: Style(bgColor: override),
        ),
      );
      await t.pumpAndSettle();
      final pixel = await sample(t, action);
      final bg = pixel(16, 0);
      final style = t.widget<AppBar>(find.byType(AppBar)).style!;
      final vars = Div.of(t.element(action));
      final contrast = ratio(style.color!, bg);
      if (contrast < 4.5 ||
          ratio(pixel(0, 0), bg) < 3 ||
          vars.currentColor != style.color ||
          (vars.currentBgColor.computeLuminance() - bg.computeLuminance()).abs() > .01) {
        failures.add(
          '$mode : $bg, 标题 ${contrast.toStringAsFixed(2)}，图标 ${ratio(pixel(0, 0), bg).toStringAsFixed(2)}，变量 ${vars.currentColor}/${vars.currentBgColor}',
        );
      }
    }
    expect(failures, isEmpty);
  });

  testWidgets('临界明度的图标聚焦、按住均可辨识，波纹在圆内，禁用项不响应', (t) async {
    for (final (fill, type) in const <(Color, ThemeType?)>[
      (Color(0xff757575), null),
      (Color(0xff767676), null),
      (Color(0xff888888), null),
      (Color(0xff6200ee), ThemeType.primary),
      (Color(0xff767676), ThemeType.warning),
    ]) {
      var activated = 0;
      await t.pumpWidget(
        scene(
          bar: Style(bgColor: fill),
          type: type,
          onTap: () => activated++,
        ),
      );
      await t.pumpAndSettle();
      final idle = await sample(t, action);
      final blocked = await sample(t, disabled);
      await t.tap(disabled);
      await t.pumpAndSettle();
      final unchanged = await sample(t, disabled);
      expect(unchanged(0, 0), blocked(0, 0));
      expect(unchanged(16, 0), blocked(16, 0));
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      final focused = await sample(t, action);
      expect(focused(16, 0), isNot(idle(16, 0)));
      expect(ratio(focused(0, 0), focused(16, 0)), greaterThanOrEqualTo(3));
      await t.sendKeyDownEvent(LogicalKeyboardKey.space);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final held = await sample(t, action);
      await t.sendKeyUpEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(activated, 1);
      expect(held(27, 0), isNot(idle(27, 0)));
      expect(held(25, 25), idle(25, 25));
      expect(ratio(held(0, 0), held(16, 0)), greaterThanOrEqualTo(3), reason: '$fill 按住图标与背景');
      await t.pumpWidget(const SizedBox.shrink());
    }
  }, variant: windows);

  testWidgets('顶栏的标题、图标与图标按钮局部色独立，悬停跟随最终图标色', (t) async {
    const theme = Style(bgColor: .new(0xffeeeeee), color: .new(0xff112244), iconColor: .new(0xff000077));
    const override = Style(iconColor: .new(0xff880000));
    await t.pumpWidget(scene(inherited: theme, button: override));
    await t.pumpAndSettle();
    final idle = await sample(t, action);
    expect(idle(0, 0), override.iconColor);
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(t.getCenter(action));
    await t.pumpAndSettle();
    final hover = await sample(t, action);
    expect(hover(16, 0).r, greaterThan(hover(16, 0).g));
    expect(t.widget<AppBar>(find.byType(AppBar)).style?.color, theme.color);
    await t.pumpWidget(scene(inherited: theme));
    await t.pumpAndSettle();
    expect((await sample(t, action))(0, 0), theme.iconColor);
    await t.pumpWidget(
      scene(
        inherited: theme,
        buttonTheme: const .new(style: override),
      ),
    );
    await t.pumpAndSettle();
    expect((await sample(t, action))(0, 0), override.iconColor);
    expect(t.getSize(action), const Size(48, 56));
  }, variant: windows);

  testWidgets('同色的语义操作不会融进主色顶栏，加载环按顶栏而非页面计算', (t) async {
    await t.pumpWidget(scene(type: .primary));
    await t.pumpAndSettle();
    final idle = await sample(t, action);
    expect(ratio(idle(0, 0), idle(16, 0)), greaterThanOrEqualTo(3));
    await t.pumpWidget(scene(loading: true));
    await t.pump();
    await t.pump(const Duration(milliseconds: 240));
    final frame = await sample(t, action);
    final background = frame(0, 0);
    var peak = 1.0;
    // 只取弧线着色最完整的像素，避免抗锯齿边缘或下层图标的颜色影响判断。
    for (var y = -12; y < 12; y++) {
      for (var x = -12; x < 12; x++) {
        final value = ratio(frame(x, y), background);
        if (value > peak) peak = value;
      }
    }
    expect(background, idle(16, 0));
    expect(peak, greaterThanOrEqualTo(3));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('深色顶栏按钮继承分层样式，局部颜色、禁用和加载设置优先', (t) async {
    const theme = Style(
      onDark: .new(
        bgColor: .new(0xcc202044),
        vars: {
          Tokens.iconButton: AndroidIconButtonThemeData(
            style: .new(
              iconColor: .new(0xff33ddff),
              onDisabled: .new(iconColor: .new(0xffdddddd), opacity: 1),
            ),
          ),
        },
      ),
    );
    const inherited = AndroidIconButtonThemeData(style: .new(iconColor: .new(0xffddffaa), width: 54));
    const local = Style(
      onDark: .new(iconColor: .new(0xffffbb33)),
      onDisabled: .new(iconColor: .new(0xffeeddcc), opacity: .7),
    );
    Widget host({Style? button, bool loading = false}) =>
        scene(mode: .dark, inherited: theme, buttonTheme: inherited, button: button, loading: loading);
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    expect(t.getSize(action), const Size(54, 56));
    expect((await sample(t, action))(0, 0), const Color(0xff33ddff));
    expect((await sample(t, disabled))(0, 0), const Color(0xffdddddd));
    await t.pumpWidget(host(button: local));
    await t.pumpAndSettle();
    expect((await sample(t, action))(0, 0), const Color(0xffffbb33));
    await t.pumpWidget(host(button: local, loading: true));
    await t.pump(const Duration(milliseconds: 220));
    expect(t.widget<Progress>(find.byType(Progress)).color, const Color(0xffeeddcc));
    expect(
      t
          .widget<Div>(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true).first)
          .style!
          .onDisabled!
          .opacity,
      .7,
    );
    await t.pumpWidget(const SizedBox.shrink());
  });
}
