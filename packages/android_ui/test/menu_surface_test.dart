import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);
  Finder row(String value) => find
      .ancestor(
        of: label(value),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;

  double ratio(Color a, Color b) {
    final x = a.computeLuminance() + .05;
    final y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  testWidgets('半透明菜单与菜单栏在实际底色上显示标题、状态、图标和快捷键，禁用项只减淡一次', (t) async {
    const panel = Color(0x99ffffff);
    const page = Color(0xff121212);
    const commands = [
      MenuItem.group(title: '操作'),
      MenuItem(title: '启用', selected: true, shortcut: Shortcut.copy),
      MenuItem(title: '编辑', leading: Icons.share, shortcut: Shortcut.cut),
      MenuItem(title: '锁定', disabled: true, leading: Icons.undo, shortcut: Shortcut.paste),
    ];
    await t.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: const .new(bgColor: page, vars: {Tokens.currentBgColor: page}),
          child: const Column(
            mainAxisSize: .min,
            children: [
              AndroidMenuBar(
                style: .new(bgColor: panel),
                items: [MenuItem(title: '文件', children: commands)],
              ),
              AndroidMenu(
                style: .new(
                  style: .new(bgColor: panel, boxShadow: []),
                ),
                items: commands,
              ),
            ],
          ),
        ),
        brightness: .dark,
      ),
    );
    await t.pumpAndSettle();
    final surface = Color.alphaBlend(panel, page);
    final group = Div.of(t.element(label('操作'))).textStyle.color!;
    expect(ratio(Color.alphaBlend(group, surface), surface), greaterThanOrEqualTo(4.5));
    final root = find.byWidgetPredicate((w) => w is Div && w.key == const ValueKey<Object>('文件'));
    for (final target in [root, row('启用'), row('编辑')]) {
      final style = t.widget<Div>(target).style!;
      for (final state in [style, style.onHover!, style.onFocusVisible!]) {
        final background = state.bgColor == null ? surface : Color.alphaBlend(state.bgColor!, surface);
        final text = Color.alphaBlend(state.color ?? style.color!, background);
        final icon = Color.alphaBlend(state.iconColor ?? style.iconColor!, background);
        expect(ratio(text, background), greaterThanOrEqualTo(4.5), reason: '$target $text / $background');
        expect(ratio(icon, background), greaterThanOrEqualTo(3));
      }
    }
    for (final command in commands.skip(1)) {
      final shortcut = find.byWidgetPredicate((w) => w is Div && w.child == command.shortcut!.label);
      final title = Div.of(t.element(label(command.title! as String))).textStyle.color!;
      expect(t.widget<Div>(shortcut).style?.opacity ?? 1, 1);
      final hint = t.renderObject<RenderDiv>(shortcut).committedResolvedStyle.textStyle.color!;
      if (command.disabled) {
        expect(hint, title);
        expect(hint.a, closeTo(.38, .001));
      } else {
        final fill = t.widget<Div>(row(command.title! as String)).style!.bgColor;
        final bg = fill == null ? surface : Color.alphaBlend(fill, surface);
        expect(ratio(Color.alphaBlend(hint, bg), bg), greaterThanOrEqualTo(4.5));
      }
    }
  }, variant: desktop);

  testWidgets('暗色浮层随海拔区分于卡片，零海拔与指定颜色不再额外叠色', (t) async {
    const custom = Color(0xff202129);
    Future<Color> background(Style theme) async {
      await t.pumpWidget(
        AndroidTestHost.build(
          AndroidMenu(
            style: .new(style: theme),
            items: const [AndroidMenuItem(title: '保存')],
          ),
          brightness: .dark,
        ),
      );
      await t.pumpAndSettle();
      final panel = t.widget<Menu>(find.byType(Menu)).style.style!.bgColor!;
      expect(Div.of(t.element(label('保存'))).currentBgColor, panel);
      return panel;
    }

    final flat = await background(const .new(boxShadow: []));
    expect(flat, Div.of(t.element(label('保存'))).cardColor);
    final floating = await background(const .new());
    expect(ratio(flat, floating), greaterThan(1.2));
    expect(await background(const .new(bgColor: custom)), custom);
  });

  testWidgets('选中命令能辨认悬停与键盘焦点，普通快捷键弱于标题但仍可读', (t) async {
    for (final mode in Brightness.values) {
      await t.pumpWidget(
        AndroidTestHost.build(
          const AndroidMenu(
            items: [
              AndroidMenuItem(title: '复制', autofocus: true, shortcut: .copy, leading: Icons.content_copy),
              AndroidMenuItem(title: '收藏', selected: true),
            ],
          ),
          brightness: mode,
        ),
      );
      await t.pumpAndSettle();
      final shortcut = find.byWidgetPredicate((w) => w is Div && w.child == Shortcut.copy.label);
      final hint = t.renderObject<RenderDiv>(shortcut).committedResolvedStyle.textStyle.color!;
      final vars = Div.of(t.element(label('复制')));
      expect(hint, isNot(vars.currentColor));
      expect(ratio(Color.alphaBlend(hint, vars.currentBgColor), vars.currentBgColor), greaterThanOrEqualTo(4.5));
      expect(t.getCenter(shortcut).dy, t.getCenter(label('复制')).dy);
      final target = row('收藏');
      final style = t.widget<Div>(target).style!;
      Color? fill() => t.renderObject<RenderDiv>(target).committedResolvedStyle.box.bgColor;
      final idle = fill();
      expect(idle, style.bgColor);
      await t.sendKeyEvent(.arrowDown);
      await t.pumpAndSettle();
      expect(fill(), style.onFocusVisible!.bgColor);
      expect(fill(), isNot(idle));
      await t.sendKeyEvent(.arrowUp);
      await t.pumpAndSettle();
      expect(fill(), idle);
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.moveTo(t.getCenter(target));
      await t.pumpAndSettle();
      expect(fill(), style.onHover!.bgColor);
      expect(fill(), isNot(idle));
      await mouse.removePointer();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
    }
  }, variant: desktop);

  testWidgets('列表、选中行和菜单在触屏或鼠标下达到同一个旧版按压色，取消后不残留', (t) async {
    final frame = GlobalKey();
    var calls = 0;

    // 样本来自 el 8530886d 同一张卡片。取文字以外的实心像素，不从样式反推叠加结果。
    Future<void> check(Offset point, int rgb) async {
      final node = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
      final local = node.globalToLocal(point);
      final sample = await t.runAsync(() async {
        final image = await node.toImage();
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          final index = (local.dy.floor() * image.width + local.dx.floor()) * 4;
          return [for (var i = 0; i < 3; i++) bytes.getUint8(index + i)];
        } finally {
          image.dispose();
        }
      });
      for (var i = 0; i < 3; i++) {
        expect(sample![i], closeTo((rgb >> (16 - i * 8)) & 255, 1), reason: '$point: $sample');
      }
    }

    for (final dark in [false, true]) {
      await t.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: frame,
            child: SizedBox(
              width: 268,
              child: AndroidCard(
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    AndroidListTile(title: '列表', onTap: (_) => calls++),
                    AndroidListTile(title: '选中', selected: true, onTap: (_) => calls++),
                    AndroidMenu(
                      autofocus: false,
                      style: const .new(style: .new(boxShadow: [])),
                      items: [AndroidMenuItem(title: '命令', onPressed: () => calls++)],
                    ),
                  ],
                ),
              ),
            ),
          ),
          brightness: dark ? .dark : .light,
        ),
      );
      await t.pumpAndSettle();
      final surface = dark ? 0x252525 : 0xffffff;
      for (final (target, idle, held) in [
        (find.byType(AndroidListTile).first, surface, dark ? 0x484848 : 0xdbdbdb),
        (find.byType(AndroidListTile).last, dark ? 0x38253b : 0xf2ebfe, dark ? 0x492550 : 0xd9c3fb),
        (row('命令'), surface, dark ? 0x6f6f6f : 0xa8a8a8),
      ]) {
        final spot = t.getCenter(target);
        await check(spot, idle);
        for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
          final pointer = await t.createGesture(kind: kind);
          if (kind == .mouse) {
            await pointer.moveTo(spot);
            await t.pumpAndSettle();
          }
          await pointer.down(spot);
          await t.pump();
          await t.pump(const .new(milliseconds: 300));
          await check(spot, held);
          await pointer.cancel();
          if (kind == .mouse) await pointer.removePointer();
          await t.pumpAndSettle();
          await check(spot, idle);
        }
      }
    }
    expect(calls, 0);
  }, variant: desktop);

  testWidgets('分界灰底上的图标在悬停、按压期间仍清晰，并仅执行一次', (t) async {
    const boundary = ValueKey('菜单状态');
    const glyph = Icon.svg('<svg viewBox="0 0 24 24"><path fill="currentColor" d="M6 6h12v12H6z"/></svg>');
    var taps = 0;
    await t.pumpWidget(
      AndroidTestHost.build(
        RepaintBoundary(
          key: boundary,
          child: Div(
            style: const .new(bgColor: .new(0xffffffff), vars: {Tokens.currentBgColor: Color(0xffffffff)}),
            child: AndroidMenu(
              style: const .new(
                style: .new(bgColor: .new(0x88000000), boxShadow: []),
              ),
              items: [MenuItem(title: '共享', leading: glyph, onPressed: () => taps++)],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final icon = find.byWidget(glyph);
    final node = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
    final spot = node.globalToLocal(t.getCenter(icon));
    // 在矢量方块的中心和旁边取像素；检测真实图标与波纹的叠色，而非样式声明。
    Future<Color> sample() async {
      final colors = await t.runAsync(() async {
        final image = await node.toImage();
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          Color pixel(int offset) {
            final index = ((spot.dy.floor() * image.width) + spot.dx.floor() + offset) * 4;
            return Color.fromARGB(255, bytes.getUint8(index), bytes.getUint8(index + 1), bytes.getUint8(index + 2));
          }

          return (pixel(0), pixel(10));
        } finally {
          image.dispose();
        }
      });
      expect(ratio(colors!.$1, colors.$2), greaterThanOrEqualTo(3), reason: '$colors');
      return colors.$2;
    }

    final idle = await sample();
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(t.getCenter(icon));
    await t.pumpAndSettle();
    final hover = await sample();
    expect(hover, isNot(idle));
    await mouse.down(t.getCenter(icon));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(await sample(), isNot(hover));
    await mouse.up();
    await t.pumpAndSettle();
    expect(taps, 1);
  }, variant: desktop);

  testWidgets('白面板下的独立深底行、主题行与子菜单重新选色，明确指定的颜色仍优先', (t) async {
    const dark = Color(0xff202020);
    const custom = Color(0xffacefed);
    const hover = Color(0xff223344);
    const commands = [
      MenuItem(
        title: '更多',
        autofocus: true,
        submenuStyle: MenuStyle(style: .new(bgColor: dark)),
        children: [
          MenuItem(title: '子项'),
          MenuItem(title: '子选项', selected: true),
        ],
      ),
      MenuItem(
        title: '独立',
        style: .new(bgColor: dark),
      ),
      MenuItem(title: '主题'),
      MenuItem(
        title: '定制',
        style: .new(
          bgColor: dark,
          color: custom,
          onHover: .new(bgColor: hover),
        ),
      ),
    ];
    await t.pumpWidget(
      AndroidTestHost.build(
        const Div(
          style: .new(
            vars: {Tokens.menu: MenuStyle(itemStyle: .new(bgColor: dark))},
          ),
          child: AndroidMenu(items: commands),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsNWidgets(2));
    for (final name in ['独立', '主题', '子项', '子选项']) {
      final vars = Div.of(t.element(label(name)));
      expect(vars.currentBgColor, dark, reason: name);
      final style = t.widget<Div>(row(name)).style!;
      final hover = Color.alphaBlend(style.onHover!.bgColor!, dark);
      expect(ratio(vars.textStyle.color!, hover), greaterThanOrEqualTo(4.5), reason: name);
      if (name == '独立' || name == '主题') expect(style.onHover!.bgColor!.a, 1);
    }
    expect(Div.of(t.element(label('定制'))).textStyle.color, custom);
    expect(t.widget<Div>(row('定制')).style!.onHover!.bgColor, hover);
  }, variant: desktop);

  testWidgets('320 窄屏大字号长菜单：方向键自动滚动，跳过禁用并激活当前可见行', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 400);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const target = ValueKey('目标');
    final log = <int>[];
    await t.pumpWidget(
      AndroidTestHost.build(
        AndroidPopupMenu(
          menus: [for (var i = 0; i < 40; i++) MenuItem(title: '命令 $i', disabled: i == 8, onPressed: () => log.add(i))],
          child: const Div(
            key: target,
            style: .new(width: 100, height: 52, bgColor: .new(0xffeeeeee)),
          ),
        ),
        direction: .rtl,
      ),
    );
    await t.tap(find.byKey(target));
    await t.pumpAndSettle();
    final panel = t.getRect(find.byType(Menu));
    expect(t.getRect(row('命令 16')).top, greaterThan(panel.bottom));
    for (var i = 0; i < 16; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
    }
    final active = row('命令 16');
    final bounds = t.getRect(active);
    expect(bounds.top, greaterThanOrEqualTo(panel.top));
    expect(bounds.bottom, lessThanOrEqualTo(panel.bottom));
    expect(active.hitTestable(), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(log, [16]);
    expect(find.byType(Menu), findsNothing);
  }, variant: desktop);
}
