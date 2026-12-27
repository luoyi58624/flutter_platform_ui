import 'package:core_widgets/cores.dart' as core show Div, Menu, Text;
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  final windows = TargetPlatformVariant({.windows});
  const entries = [
    MenuItem(
      title: '文件(F)',
      children: [MenuItem(title: '打开(O)')],
    ),
    MenuItem(
      title: '编辑(E)',
      children: [MenuItem(title: '保存(S)')],
    ),
  ];

  testWidgets('宽松菜单栏保留 24 高；F10 和方向键只移动一个可见焦点框', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      WinStage.build(
        RepaintBoundary(
          key: key,
          child: const WinMenuBar(compact: false, items: entries),
        ),
        width: 400,
      ),
    );
    await t.pumpAndSettle();
    final bar = t.getRect(find.byType(WinMenuBar));
    expect(bar.height, 24);
    final next = t.getRect(find.byKey(const ValueKey<Object>('编辑(E)')).first).left - bar.left;
    await t.sendKeyEvent(.f10);
    await t.pumpAndSettle();
    final focused = await Pixels.read(t, key);
    focused.check(3, 2, 0xe5f3ff);
    focused.check(next.round() + 3, 2, 0xffffff);
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    final moved = await Pixels.read(t, key);
    moved.check(3, 2, 0xffffff);
    moved.check(next.round() + 3, 2, 0xe5f3ff);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    final idle = await Pixels.read(t, key);
    idle.check(next.round() + 3, 2, 0xffffff);
    await t.sendKeyEvent(.keyF);
    await t.pumpAndSettle();
    expect(find.byType(core.Menu), findsNothing);
  }, variant: windows);

  for (final (dpr, line, gutter) in const [(1.0, 22, 31), (1.75, 31, 40)]) {
    for (final rtl in [false, true]) {
      testWidgets('Win10 面板 ${dpr}x ${rtl ? 'RTL' : 'LTR'}：勾选底板、图标列、分隔线和悬停', (t) async {
        final key = GlobalKey();
        t.view.devicePixelRatio = dpr;
        t.view.physicalSize = const Size(500, 320) * dpr;
        addTearDown(t.view.reset);
        const menu = WinMenu(
          autofocus: false,
          style: .new(style: .new(width: 280)),
          items: [
            MenuItem(title: '换行(W)', selected: true),
            MenuItem.divider(),
            MenuItem(title: '退出(X)'),
            MenuItem(title: '粘贴(P)', shortcut: .paste, disabled: true),
            MenuItem(
              title: '查看(V)',
              children: [MenuItem(title: '显示')],
            ),
          ],
        );
        await t.pumpWidget(
          WinStage.build(
            Align(
              alignment: .topLeft,
              child: RepaintBoundary(key: key, child: menu),
            ),
            width: 500,
            rtl: rtl,
          ),
        );
        await t.pumpAndSettle();
        final panel = t.getRect(find.byType(core.Menu));
        expect(panel.height * dpr, closeTo(6 + 4 * line + 7, .01));
        final label = find.byWidgetPredicate((w) => w is core.Text && w.data == '退出(X)');
        final title = t.getRect(label);
        final start = rtl ? panel.right - title.right : title.left - panel.left;
        expect(start * dpr, closeTo(gutter + 4, .01));

        final normal = await Pixels.read(t, key);
        int x(int fromStart) => rtl ? normal.width - fromStart - 1 : fromStart;
        final split = line + 6;
        normal.check(x(0), 2, 0xcccccc);
        normal.check(x(1), 4, 0xf2f2f2);
        normal.check(x(3), 3, 0x90c8f6);
        normal.check(x(3 + line - 1), 3, 0x90c8f6);
        normal.check(x(3 + line), 3, 0xf0f0f0);
        normal.check(x(gutter - 1), split, 0xf0f0f0);
        normal.check(x(gutter), split - 1, 0xf2f2f2);
        normal.check(x(gutter), split, 0xd7d7d7);
        normal.check(x(gutter), split + 1, 0xf2f2f2);
        normal.check(x(normal.width - 4), split, 0xd7d7d7);
        normal.check(x(normal.width - 3), split, 0xf2f2f2);

        final mouse = await t.createGesture(kind: .mouse);
        await mouse.addPointer(location: const Offset(430, 240));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(title.center);
        await t.pumpAndSettle();
        final hot = await Pixels.read(t, key);
        final y = split + 4;
        hot.check(x(2), y, 0xf2f2f2);
        hot.check(x(3), y, 0x90c8f6);
        hot.check(x(gutter), y, 0x91c9f7);
        hot.check(x(hot.width - 4), y, 0x91c9f7);
        hot.check(x(hot.width - 3), y, 0xf2f2f2);
        hot.check(x(gutter), y + line, 0xf2f2f2);
      }, variant: windows);
    }
  }

  for (final dark in [false, true]) {
    testWidgets('Win10 右键 ${dark ? '暗' : '亮'}色：无图标底板，分隔线穿过图标列，悬停铺到边框', (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(500, 320);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: WinStage.build(
            const WinContextMenu(
              style: .new(style: .new(width: 224)),
              items: [
                MenuItem(title: '显示图标', selected: true),
                MenuItem.divider(),
                MenuItem(title: '粘贴', shortcut: .paste, disabled: true),
                MenuItem(title: '刷新'),
              ],
              child: SizedBox.expand(),
            ),
            dark: dark,
            width: 500,
          ),
        ),
      );
      final mouse = await t.createGesture(kind: .mouse, buttons: kSecondaryMouseButton);
      await mouse.addPointer(location: const Offset(40, 40));
      addTearDown(mouse.removePointer);
      await mouse.down(const Offset(40, 40));
      await mouse.up();
      await t.pumpAndSettle();
      final panel = t.getRect(find.byType(core.Menu));
      expect(panel, const Rect.fromLTWH(40, 40, 224, 79));
      final label = t.getRect(find.byWidgetPredicate((w) => w is core.Text && w.data == '显示图标'));
      expect(label.left - panel.left, 34);
      final normal = await Pixels.read(t, key);
      final fill = dark ? 0x2b2b2b : 0xf2f2f2;
      final edge = dark ? 0x555555 : 0xa0a0a0;
      final rule = dark ? 0x505050 : 0xcccccc;
      normal.check(40, 43, edge);
      normal.check(41, 43, fill);
      normal.check(45, 55, fill);
      normal.check(47, 68, fill);
      normal.check(48, 68, rule);
      normal.check(255, 68, rule);
      normal.check(256, 68, fill);

      await mouse.moveTo(label.center);
      await t.pumpAndSettle();
      final over = await Pixels.read(t, key);
      final hot = dark ? 0x414141 : 0xffffff;
      over.check(40, 44, edge);
      over.check(41, 44, hot);
      over.check(262, 64, hot);
      over.check(263, 64, edge);
      over.check(44, 65, fill);
      await mouse.moveTo(const Offset(90, 81));
      await t.pumpAndSettle();
      final disabled = await Pixels.read(t, key);
      disabled.check(45, 81, fill);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(find.byType(core.Menu), findsNothing);
    }, variant: windows);
  }

  for (final (dpr, height) in const [(1.0, 19), (1.75, 33)]) {
    testWidgets('Win10 菜单栏 ${dpr}x：热区、展开框、底线和弹出锚点对齐原生物理像素', (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(400, 300) * dpr;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        WinStage.build(
          Column(
            crossAxisAlignment: .stretch,
            children: [
              RepaintBoundary(
                key: key,
                child: const WinMenuBar(items: entries),
              ),
            ],
          ),
          width: 400,
        ),
      );
      await t.pumpAndSettle();
      final file = find.byWidgetPredicate((w) => w is core.Div && w.key == const ValueKey<Object>('文件(F)'));
      final box = t.getRect(file);
      expect(box.topLeft, Offset.zero);
      expect(box.height * dpr, closeTo(height, .001));
      expect(t.getSize(find.byType(WinMenuBar)).height * dpr, closeTo(height + 1, .001));
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: const Offset(350, 100));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(box.center);
      await t.pumpAndSettle();
      final hover = await Pixels.read(t, key);
      hover.check(3, 0, 0xcce8ff);
      hover.check(3, 1, 0xe5f3ff);
      hover.check(3, height - 1, 0xc2def5);
      hover.check(3, height, 0xf2f2f2);
      hover.check(hover.width - 5, 1, 0xffffff);
      hover.check(hover.width - 5, height - 1, 0xf2f2f2);

      await mouse.down(box.center);
      await t.pumpAndSettle();
      final tap = await Pixels.read(t, key);
      tap.check(3, 0, 0x99d1ff);
      tap.check(3, 1, 0xcce8ff);
      await mouse.up();
      await t.pumpAndSettle();
      final panel = t.getRect(find.byType(core.Menu));
      expect(panel.left, box.left);
      expect(panel.top * dpr, closeTo(height, .001));
      final open = await Pixels.read(t, key);
      open.check(3, 0, 0x99d1ff);
      open.check(3, 1, 0xcce8ff);
      open.check(3, height - 1, 0x91c9f7);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(find.byType(core.Menu), findsNothing);
    }, variant: windows);
  }
}
