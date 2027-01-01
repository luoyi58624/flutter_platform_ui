import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart' show Progress;
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  double contrast(Color ink, Color surface) {
    final a = Color.alphaBlend(ink, surface).computeLuminance() + .05;
    final b = surface.computeLuminance() + .05;
    return a < b ? b / a : a / b;
  }

  testWidgets('页面和卡片上的实心按钮按底色明暗选字色，文字和描边按钮保留语义色', (tester) async {
    for (final mode in Brightness.values) {
      for (final bg
          in mode == Brightness.light
              ? const [Color(0xfff5f5f5), Color(0xffffffff)]
              : const [Color(0xff181818), Color(0xff252431)]) {
        Components.instance = const AndroidComponents();
        await tester.pumpWidget(
          ThemeModeProvider(
            data: ThemeModeData(brightness: mode),
            child: App(
              child: Directionality(
                textDirection: .ltr,
                child: Div(
                  style: Style(bgColor: bg, vars: {Tokens.currentBgColor: bg}),
                  child: Wrap(
                    children: [
                      for (final type in ThemeType.values)
                        for (final variant in ComponentVariant.values)
                          Button(type: type, variant: variant, child: '${type.name} ${variant.name}'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final buttons = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
        final theme = Div.of(tester.element(buttons.first));
        final controls = tester.widgetList<Div>(buttons);
        expect(controls, hasLength(ThemeType.values.length * ComponentVariant.values.length));
        for (final (i, control) in controls.indexed) {
          final style = control.style!;
          final type = ThemeType.values[i ~/ ComponentVariant.values.length];
          final variant = ComponentVariant.values[i % ComponentVariant.values.length];
          final brand = theme.getColor(type);
          final filled = variant == .base || variant == .flat;
          final background = filled ? brand : AndroidColors.transparent;
          final ink = filled ? (brand.isDark ? white : black) : brand;
          expect(style.bgColor, background);
          expect(style.color, ink, reason: '$mode $type $variant');
          expect(style.iconColor, ink);
          expect(style.vars?[Tokens.currentColor], ink);
          expect(style.border?.borderTop.borderColor, variant == .outline ? ink : null);
          expect(style.onHover?.bgColor, isNull, reason: '悬停色只由波纹层叠加');
        }
      }
    }
  });

  final rings = find.byType(Progress);
  // 从圆环中间采集实际底色，比较弧线中着色最完整的像素，避免计算抗锯齿边缘。
  Future<void> check(WidgetTester tester, GlobalKey key, String phase) async {
    final frame = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final origin = frame.localToGlobal(Offset.zero);
    final regions = [for (final ring in rings.evaluate()) tester.getRect(find.byWidget(ring.widget)).shift(-origin)];
    await tester.runAsync(() async {
      final image = await frame.toImage();
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        Color at(int x, int y) {
          final offset = 4 * (y * image.width + x);
          return Color.fromARGB(255, bytes.getUint8(offset), bytes.getUint8(offset + 1), bytes.getUint8(offset + 2));
        }

        for (final (index, region) in regions.indexed) {
          final bg = at(region.center.dx.floor(), region.center.dy.floor());
          var peak = 1.0;
          for (var y = region.top.floor(); y < region.bottom; y++) {
            for (var x = region.left.floor(); x < region.right; x++) {
              final ratio = contrast(at(x, y), bg);
              if (ratio > peak) peak = ratio;
            }
          }
          expect(peak, greaterThanOrEqualTo(3), reason: '$phase 加载环 $index：$bg');
        }
      } finally {
        image.dispose();
      }
    });
  }

  testWidgets('从报名点击进入加载：400ms 波纹仍在时与淡出后都可读，不重挂文字或图标', (tester) async {
    final waves = find.byWidgetPredicate(
      (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
    );
    for (final mode in Brightness.values) {
      final dark = mode == .dark;
      final surface = dark ? const Color(0xff252431) : const Color(0xffffffff);
      final primary = dark ? const Color(0xffb9a5ff) : const Color(0xff5933c5);
      for (final variant in <ComponentVariant?>[.base, .text, null]) {
        final key = GlobalKey();
        final loading = ValueNotifier(false);
        addTearDown(loading.dispose);
        const label = Key('保留内容');
        await tester.pumpWidget(
          AndroidTestHost.build(
            RepaintBoundary(
              key: key,
              child: MediaQuery(
                data: const MediaQueryData(size: Size(320, 760), textScaler: TextScaler.linear(1.5)),
                child: Div(
                  style: Style(width: 288, vars: {ThemeType.primary: primary}),
                  child: Card(
                    style: Style(bgColor: surface, padding: const EdgeInsets.all(12)),
                    child: Wrap(
                      children: [
                        ValueListenableBuilder(
                          valueListenable: loading,
                          builder: (_, busy, _) => variant == null
                              ? IconButton(
                                  loading: busy,
                                  icon: const SizedBox.square(key: label, dimension: 24),
                                  onTap: (_) => loading.value = true,
                                )
                              : Button(
                                  type: .primary,
                                  variant: variant,
                                  loading: busy,
                                  child: const Div(key: label, child: '立即报名'),
                                  onTap: (_) => loading.value = true,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            direction: .rtl,
            brightness: mode,
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        final content = find.byKey(label);
        final original = tester.element(content);
        await tester.tapAt(tester.getCenter(content));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(waves, findsOneWidget);
        expect(rings, findsOneWidget);
        final spinner = tester.element(rings);
        expect(tester.element(content), same(original));
        await check(tester, key, '$mode $variant 400ms');
        await tester.pump(const Duration(milliseconds: 160));
        expect(waves, findsNothing);
        expect(tester.element(rings), same(spinner), reason: '余波结束不能重启进度环');
        await check(tester, key, '$mode $variant 560ms');
        loading.value = false;
        await tester.pump();
        expect(tester.element(content), same(original));
        // 真实设备会在波纹扩散时先绘制若干帧；底色不能从主色缓慢过渡并穿过圆环色。
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tapAt(tester.getCenter(content));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await check(tester, key, '$mode $variant 80ms');
      }
    }
  });

  testWidgets('实际加载环对合成卡面达到 3:1，悬停和点击不会改变禁用交互', (tester) async {
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    final key = GlobalKey();
    var taps = 0;
    for (final mode in Brightness.values) {
      final dark = mode == .dark;
      final bg = dark ? const Color(0xff17161f) : const Color(0xfff5f5f5);
      await tester.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: key,
            child: Div(
              style: Style(width: 560, bgColor: bg, vars: {Tokens.currentBgColor: bg}),
              child: Card(
                style: .new(
                  vars: {Tokens.card: AndroidCardThemeData(variant: .flat)},
                  bgColor: dark ? Color(0xaa4a485c) : Color(0xb3ffffff),
                ),
                child: Row(
                  mainAxisAlignment: .spaceEvenly,
                  children: [
                    for (final variant in ComponentVariant.values)
                      Button(loading: true, type: .primary, variant: variant, child: '提交', onTap: (_) => taps++),
                    IconButton(loading: true, icon: const SizedBox.square(dimension: 24), onTap: (_) => taps++),
                  ],
                ),
              ),
            ),
          ),
          brightness: mode,
        ),
      );
      await tester.pump(const Duration(milliseconds: 360));
      expect(rings, findsNWidgets(ComponentVariant.values.length + 1));
      await check(tester, key, '$mode 初始');
      for (final ring in [rings.first, rings.last]) {
        final point = tester.getCenter(ring);
        await mouse.moveTo(point);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));
        await check(tester, key, '$mode 悬停');
        await tester.tapAt(point);
        expect(taps, 0);
      }
    }
  });

  testWidgets('局部底色决定默认前景与悬停，显式配色优先', (tester) async {
    const paper = Color(0xffffffff);
    const ink = Color(0xff080610);
    const custom = Color(0xff8654ac);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      const App(
        child: Directionality(
          textDirection: .ltr,
          child: Column(
            children: [
              Button(
                style: Style(bgColor: ink),
                child: '新建',
              ),
              Button(
                type: .success,
                style: Style(bgColor: paper),
                child: '修改',
              ),
              Button(
                type: .warning,
                variant: .outline,
                style: Style(color: custom),
                child: '删除',
              ),
              Button(
                type: .success,
                variant: .flat,
                style: .new(color: custom, iconColor: ink),
                child: '保存',
              ),
            ],
          ),
        ),
      ),
    );
    final [add, edit, remove, save] = tester
        .widgetList<Div>(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true))
        .map((it) => it.style!)
        .toList();
    expect(add.color, AndroidColors.white);
    expect(edit.color, AndroidColors.black);
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    for (final (index, style) in [add, edit].indexed) {
      final host = find.byType(Button).at(index);
      await mouse.moveTo(tester.getCenter(host));
      await tester.pumpAndSettle();
      final overlay = find.descendant(
        of: host,
        matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor?.a == .04),
      );
      final tint = tester.widget<Div>(overlay).style!.bgColor!;
      expect(tint, style.color!.withValues(alpha: .04));
      expect(Color.alphaBlend(tint, style.bgColor!).computeLuminance(), index == 0 ? lessThan(.05) : greaterThan(.8));
    }
    expect(remove.color, custom);
    expect(remove.iconColor, custom);
    expect(remove.vars?[Tokens.currentColor], custom);
    expect(save.color, custom);
    expect(save.iconColor, ink);
    expect(save.vars?[Tokens.currentColor], custom);
  });
}
