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

  testWidgets('键盘进入后只给助记字符加下划线，业务键、热区与原始命令不变；鼠标打开不加线', (t) async {
    const items = [
      MenuItem(
        title: 'File(F)',
        children: [
          MenuItem(title: '另存为（A）…'),
          MenuItem(title: '不带按键'),
        ],
      ),
      MenuItem(title: 'Edit'),
      MenuItem(title: '标题'),
    ];
    final state = GlobalKey<MenuBarState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(
      WinStage.build(
        Column(
          children: [
            WinMenuBar(key: state, items: items),
            Focus(focusNode: focus, autofocus: true, child: const SizedBox(height: 30)),
          ],
        ),
        width: 480,
      ),
    );
    await t.pumpAndSettle();
    Finder root(String title) => find.byWidgetPredicate((w) => w is core.Div && w.key == ValueKey<Object>(title));
    Object? value(String title) => t.widget<core.Div>(root(title)).child;
    String? cue(Object? content) {
      if (content is! TextSpan) return null;
      final parts = content.children!.whereType<TextSpan>().where((s) => s.style?.decoration == .underline);
      return parts.single.text;
    }

    const file = 'File(F)';
    final rect = t.getRect(root(file));
    final node = t.renderObject(root(file));
    expect(value(file), file);
    await t.sendKeyEvent(.f10);
    await t.pumpAndSettle();
    expect(cue(value(file)), 'F');
    expect((value(file)! as TextSpan).text, 'File(');
    expect(cue(value('Edit')), 'E');
    expect(value('标题'), '标题');
    expect(t.getRect(root(file)), rect);
    expect(t.renderObject(root(file)), same(node));
    await t.sendKeyEvent(.keyF);
    await t.pumpAndSettle();
    expect(state.currentState!.openedKey, file);
    expect(t.widget<core.Menu>(find.byType(core.Menu)).items, same(items.first.children));
    final titles = find.descendant(of: find.byType(core.Menu), matching: find.byType(core.Text));
    final commands = t.widgetList<core.Text>(titles).map((w) => w.data).toList();
    expect(cue(commands.first), 'A');
    expect((commands.first! as TextSpan).toPlainText(), '另存为（A）…');
    expect(commands.last, '不带按键');
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(cue(value(file)), 'F');
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(value(file), file);
    await t.tap(root(file), kind: .mouse);
    await t.pumpAndSettle();
    expect(value(file), file);
    expect(t.widgetList<core.Text>(titles).first.data, '另存为（A）…');
  }, variant: windows);

  testWidgets('鼠标打开只高亮标题，方向键从第一条可用命令开始，重新打开不复用上次高亮', (t) async {
    final key = GlobalKey();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(480, 270);
    addTearDown(t.view.reset);
    var invoked = 0;
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: WinStage.build(
          Column(
            children: [
              WinMenuBar(
                items: [
                  MenuItem(
                    title: 'File',
                    children: [
                      const MenuItem(title: 'Disabled', disabled: true),
                      MenuItem(title: 'New', onPressed: () => invoked++),
                      const MenuItem(title: 'Open'),
                    ],
                  ),
                ],
              ),
            ],
          ),
          width: 420,
        ),
      ),
    );
    await t.pumpAndSettle();
    final file = find.byKey(const ValueKey<Object>('File')).first;
    Future<void> open() async {
      await t.tap(file, kind: .mouse);
      await t.pumpAndSettle();
      final panel = t.getRect(find.byType(core.Menu));
      final pixels = await Pixels.read(t, key);
      pixels.check(panel.left.round() + 32, panel.top.round() + 27, 0xf2f2f2);
    }

    await open();
    await t.sendKeyEvent(.arrowDown);
    await t.pumpAndSettle();
    final panel = t.getRect(find.byType(core.Menu));
    final focused = await Pixels.read(t, key);
    focused.check(panel.left.round() + 32, panel.top.round() + 27, 0x91c9f7);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(invoked, 1);
    expect(find.byType(core.Menu), findsNothing);
    await open();
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(find.byType(core.Menu), findsNothing);
  }, variant: windows);

  testWidgets('菜单键和 Shift+F10 显示右键助记线，鼠标重新打开时不残留', (t) async {
    final editor = FocusNode();
    addTearDown(editor.dispose);
    const label = '刷新(E)';
    final target = GlobalKey();
    await t.pumpWidget(
      WinStage.build(
        WinContextMenu(
          items: const [MenuItem(title: label)],
          child: Focus(
            focusNode: editor,
            autofocus: true,
            child: ColoredBox(key: target, color: const .new(0xffffffff), child: const SizedBox(height: 30)),
          ),
        ),
        width: 400,
      ),
    );
    final titles = find.descendant(of: find.byType(core.Menu), matching: find.byType(core.Text));
    for (final shift in [true, false]) {
      editor.requestFocus();
      await t.pumpAndSettle();
      if (shift) await t.sendKeyDownEvent(.shiftLeft);
      await t.sendKeyEvent(shift ? .f10 : .contextMenu);
      if (shift) await t.sendKeyUpEvent(.shiftLeft);
      await t.pumpAndSettle();
      final title = t.widget<core.Text>(titles).data;
      expect(title, isA<TextSpan>());
      final letter = (title! as TextSpan).children!.first as TextSpan;
      expect(letter.text, 'E');
      expect(letter.style!.decoration, TextDecoration.underline);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      await t.tap(find.byKey(target), kind: .mouse, buttons: kSecondaryMouseButton);
      await t.pumpAndSettle();
      expect(t.widget<core.Text>(titles).data, label);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
    }
  }, variant: windows);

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

  testWidgets('高对比度下外部图标与文字同时反色，移焦后恢复', (t) async {
    final icon = GlobalKey();
    for (final dark in [false, true]) {
      await t.pumpWidget(
        WinStage.build(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(highContrast: true),
              child: WinMenu(
                items: [
                  MenuItem(
                    title: '命令',
                    leading: WinIcon(.folder, key: icon),
                  ),
                  const MenuItem(title: '退出'),
                ],
              ),
            ),
          ),
          width: 450,
          dark: dark,
        ),
      );
      await t.pumpAndSettle();
      final normal = Color(dark ? 0xffffffff : 0xff000000);
      final inverse = Color(dark ? 0xff000000 : 0xffffffff);
      Color ink() => (icon.currentWidget! as WinIcon).effectiveColor(icon.currentContext!);
      expect(ink(), normal);
      await t.sendKeyEvent(.arrowDown);
      await t.pumpAndSettle();
      expect(ink(), inverse);
      await t.sendKeyEvent(.arrowDown);
      await t.pumpAndSettle();
      expect(ink(), normal);
      await t.pumpWidget(const SizedBox.shrink());
    }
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
        final last = (panel.height * dpr).round();
        normal.check(x(gutter), last - 7, 0xf2f2f2);
        normal.check(x(gutter), last - 6, 0xf0f0f0);
        normal.check(x(gutter), last - 4, 0xf0f0f0);
        normal.check(x(gutter), last - 3, 0xf2f2f2);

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

  // Win10 19044 文件视图的实际 WM_MEASUREITEM、WM_DRAWITEM 和菜单窗口边界。
  for (final (dark, dpr, row, pad, indent, ruleHeight) in const [
    (false, 1.0, 23, 5, 11, 7),
    (false, 1.75, 39, 7, 17, 12),
    (true, 1.0, 23, 5, 11, 7),
  ]) {
    testWidgets('Win10 右键 ${dark ? '暗' : '亮'}色 ${dpr}x：对齐外壳命令、分隔线及两侧悬停留白', (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(500, 320) * dpr;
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
                MenuItem(
                  title: '刷新',
                  leading: SizedBox.square(dimension: 16, child: ColoredBox(color: .new(0xff174da8))),
                ),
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
      expect(panel.topLeft, const Offset(40, 40));
      expect(panel.width, closeTo(224, .001));
      expect(panel.height * dpr, closeTo(row * 3 + pad * 2 + ruleHeight, .001));
      final label = t.getRect(find.byWidgetPredicate((w) => w is core.Text && w.data == '显示图标'));
      expect((label.left - panel.left) * dpr, closeTo(dpr == 1 ? 35 : 59, .001));
      final start = (40 * dpr).round();
      final end = (264 * dpr).round();
      final top = start + pad;
      final separator = top + row + (3 * dpr).round();
      final normal = await Pixels.read(t, key);
      final fill = dark ? 0x2b2b2b : 0xeeeeee;
      final edge = dark ? 0x555555 : 0xa0a0a0;
      final rule = dark ? 0x505050 : 0x919191;
      normal.check(start, top, edge);
      normal.check(start + 1, top, fill);
      normal.check(start + 5, top + 8, fill);
      normal.check(start + indent - 1, separator, fill);
      normal.check(start + indent, separator, rule);
      normal.check(end - indent - 1, separator, rule);
      normal.check(end - indent, separator, fill);
      normal.check(start + indent, separator + 1, fill);
      final iconLeft = start + indent;
      final iconTop = top + row * 2 + ruleHeight + (3 * dpr).round();
      final iconSize = (16 * dpr).round();
      normal.check(iconLeft, iconTop - 1, fill);
      normal.check(iconLeft, iconTop, 0x174da8);
      normal.check(iconLeft + iconSize - 1, iconTop + iconSize - 1, 0x174da8);
      normal.check(iconLeft, iconTop + iconSize, fill);

      await mouse.moveTo(label.center);
      await t.pumpAndSettle();
      final over = await Pixels.read(t, key);
      final hot = dark ? 0x414141 : 0xffffff;
      over.check(start, top, edge);
      over.check(start + 2, top, fill);
      over.check(start + 3, top - 1, fill);
      over.check(start + 3, top, hot);
      over.check(end - 4, top + row - 1, hot);
      over.check(end - 3, top + row - 1, fill);
      over.check(end - 1, top, edge);
      over.check(start + 4, top + row, fill);
      final disabledLine = top + row + ruleHeight + row ~/ 2;
      await mouse.moveTo(Offset(90, disabledLine / dpr));
      await t.pumpAndSettle();
      final disabled = await Pixels.read(t, key);
      disabled.check(start + 5, disabledLine, fill);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(find.byType(core.Menu), findsNothing);
    }, variant: windows);
  }

  testWidgets('右键面板的自然字宽落在小数像素时，悬停右边缘仍与面板边框保持整数列', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(500, 320);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: WinStage.build(
          const WinContextMenu(
            items: [
              MenuItem(title: '打开(O)'),
              MenuItem(title: '属性(R)'),
            ],
            style: .new(style: .new(width: 187.4)),
            child: SizedBox.expand(),
          ),
          width: 500,
        ),
      ),
    );
    final mouse = await t.createGesture(kind: .mouse, buttons: kSecondaryMouseButton);
    await mouse.addPointer(location: const .new(40, 40));
    addTearDown(mouse.removePointer);
    await mouse.down(const .new(40, 40));
    await mouse.up();
    await t.pumpAndSettle();
    await mouse.moveTo(const .new(80, 54));
    await t.pumpAndSettle();
    final pixels = await Pixels.read(t, key);
    pixels.check(223, 54, 0xffffff);
    pixels.check(224, 54, 0xeeeeee);
    pixels.check(225, 54, 0xeeeeee);
    pixels.check(226, 54, 0xa0a0a0);
  }, variant: windows);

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
