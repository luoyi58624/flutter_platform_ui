import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/components/basic/icon_button/index.dart' show AndroidIconButtonState;
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  testWidgets('同一图标按钮随 M2 / M3 切换圆形状态层，热区、焦点和激活动作保持独立', (tester) async {
    var calls = 0;
    final button = IconButton(icon: Icons.star, semanticLabel: '收藏', onTap: (_) => calls++);
    final surface = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    for (final version in AndroidVersion.values) {
      await tester.pumpWidget(AndroidTestHost.build(button, components: .new(version: version)));
      await tester.pumpAndSettle();
      final state = tester.state<AndroidIconButtonState>(find.byWidget(button));
      expect(tester.widget<Div>(surface).style, same(state.style));
      expect(tester.getSize(surface), const Size.square(48));
      final radius = version == AndroidVersion.m2 ? 24.0 : 20.0;
      final face = find.byWidgetPredicate((w) => w is Div && w.style?.borderRadius == BorderRadius.circular(radius));
      expect(tester.getSize(face), Size.square(radius * 2));
      expect(tester.getCenter(face), tester.getCenter(surface));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }
    expect(calls, 2);
  });

  testWidgets('收藏图标和上传环按实际卡面校正，含键盘按住、半透明语义色和局部背景', (tester) async {
    final key = GlobalKey();
    final issues = <String>[];
    // 左侧为实心矢量图标，右侧为加载环。取图标外、焦点圆内的平坦像素作为各自底色。
    Future<double> check(String stage) async {
      final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final centers = [
        for (final finder in [find.byType(IconButton).first, find.byType(IconButton).last])
          node.globalToLocal(tester.getCenter(finder)),
      ];
      return (await tester.runAsync(() async {
        final image = await node.toImage();
        try {
          final bytes = (await image.toByteData())!;
          late double surface;
          for (final (i, c) in centers.indexed) {
            double luminance(int dx, int dy) {
              final p = ((c.dy.floor() + dy) * image.width + c.dx.floor() + dx) * 4;
              return Color.fromARGB(
                    255,
                    bytes.getUint8(p),
                    bytes.getUint8(p + 1),
                    bytes.getUint8(p + 2),
                  ).computeLuminance() +
                  .05;
            }

            final bg = luminance(17, 0);
            if (i == 0) surface = bg;
            double ratio(int x, int y) {
              final ink = luminance(x, y);
              return ink > bg ? ink / bg : bg / ink;
            }

            var best = ratio(0, 0);
            if (i == 1) {
              for (var y = -12; y <= 12; y++) {
                for (var x = -12; x <= 12; x++) {
                  final value = ratio(x, y);
                  if (value > best) best = value;
                }
              }
            }
            if (best < 3) issues.add('$stage ${i == 0 ? "收藏" : "上传环"} $best');
          }
          return surface;
        } finally {
          image.dispose();
        }
      }))!;
    }

    for (final (type, surface, brand, fill) in const <(ThemeType?, Color, Color?, Color?)>[
      (.warning, Color(0xffffffff), null, null),
      (.warning, Color(0xff252431), Color(0xffb58b51), null),
      (.warning, Color(0xff131212), Color(0x33ffffff), null),
      (.warning, Color(0xffeeeeee), Color(0xff101010), Color(0xe6000000)),
      (null, Color(0xff757575), null, null),
      (null, Color(0xffffffff), null, null),
      (null, Color(0xff252431), null, null),
      (null, Color(0xfff0f0f0), null, Color(0xff181818)),
    ]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 160,
              height: 80,
              child: AndroidCard(
                style: Style(
                  bgColor: surface,
                  vars: {ThemeType.warning: ?brand, ThemeType.primary: const Color(0xffb9a5ff)},
                ),
                child: Row(
                  mainAxisAlignment: .spaceEvenly,
                  children: [
                    IconButton(
                      icon: const Icon.svg(
                        '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M6 6h12v12H6z"/></svg>',
                      ),
                      type: type,
                      style: Style(bgColor: fill),
                      onTap: (_) {},
                    ),
                    IconButton(
                      icon: Icons.file_upload,
                      type: .primary,
                      loading: true,
                      style: Style(bgColor: fill),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      final idle = await check('$surface 静止');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final held = await check('$surface 键盘按住');
      expect(held, isNot(idle), reason: '保留按压反馈');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
    expect(issues, isEmpty);
  }, variant: TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('普通禁用透明度不变，加载时保留调用方的图标色与透明度', (tester) async {
    final button = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    Widget page(bool loading, [Style? style, ThemeType? type]) => AndroidTestHost.build(
      IconButton(
        icon: const SizedBox.square(dimension: 24),
        type: type,
        disabled: true,
        loading: loading,
        style: style,
      ),
    );
    await tester.pumpWidget(page(false));
    expect(tester.widget<Div>(button).style!.onDisabled!.opacity, .38);
    await tester.pumpWidget(page(false, const Style(bgColor: Color(0x00000000))));
    expect(tester.widget<Div>(button).style!.iconColor, isNull, reason: '透明按钮保留祖先图标色');
    const custom = Color(0xff123456);
    await tester.pumpWidget(page(false, const Style(bgColor: custom, iconColor: custom), .warning));
    expect(tester.widget<Div>(button).style!.iconColor, custom);
    await tester.pumpWidget(page(true, const Style(iconColor: custom, opacity: .7)));
    expect(tester.widget<Progress>(find.byType(Progress)).color, custom);
    expect(tester.widget<Div>(button).style!.onDisabled!.opacity, .7);
    await tester.pumpWidget(
      page(
        true,
        const Style(
          iconColor: Color(0xff654321),
          onDisabled: Style(iconColor: custom, opacity: .4),
        ),
      ),
    );
    expect(tester.widget<Progress>(find.byType(Progress)).color, custom);
    expect(tester.widget<Div>(button).style!.onDisabled!.opacity, .4);
  });

  testWidgets('语义色与加载保持 48 热区和原图标状态，禁用不重复激活，卸载停止进度', (tester) async {
    var taps = 0;
    final child = GlobalKey();
    Widget scene(bool loading) => AndroidTestHost.build(
      IconButton(
        icon: SizedBox(key: child, width: 24, height: 24),
        type: .warning,
        loading: loading,
        semanticLabel: '上传中',
        onTap: (_) => taps++,
      ),
    );
    await tester.pumpWidget(scene(false));
    final original = child.currentContext;
    final button = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    expect(tester.getSize(button), Size(48, 48));
    final color = Div.of(tester.element(button)).getColor(ThemeType.warning);
    expect(tester.widget<Div>(button).style!.iconColor, color);
    await tester.pumpWidget(scene(true));
    await tester.pump(Duration(milliseconds: 200));
    expect(child.currentContext, same(original));
    expect(tester.getSize(button), Size(48, 48));
    expect(tester.widget<Div>(button).disabled, true);
    expect(tester.renderObject<RenderDiv>(button).semantics!.properties.label, '上传中');
    await tester.tap(button);
    await tester.pump(Duration(milliseconds: 200));
    expect(taps, 0);
    expect(find.byType(Progress), findsOneWidget);
    expect(tester.getSize(find.byType(Progress)), Size(24, 24));
    await tester.pumpWidget(scene(false));
    await tester.pumpAndSettle();
    expect(child.currentContext, same(original));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.pumpWidget(SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
