import 'dart:convert' show utf8;
import 'dart:ui' show ImageByteFormat, SemanticsAction, SemanticsRole;

import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/icon/loader.dart' show IconLoader;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart'
    show MatrixUtils, RenderRepaintBoundary, SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  Widget host(
    List<ElMenuItem>? menus,
    List<bool> changes, {
    Offset offset = Offset.zero,
    EdgeInsets viewportPadding = EdgeInsets.zero,
    ElHoverIntent hoverIntent = ElMenu.defaultHoverIntent,
  }) => WidgetsApp(
    color: Color(0xffffffff),
    builder: (context, child) => Overlay.wrap(
      child: ElContextMenu(
        offset: offset,
        viewportPadding: viewportPadding,
        hoverIntent: hoverIntent,
        menus: menus,
        onOpenChanged: changes.add,
        child: ElView(style: ElStyle(bgColor: Color(0xffffffff))),
      ),
    ),
  );

  Future<void> rightClick(WidgetTester tester, Offset position) async {
    await tester.tapAt(
      position,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
  }

  for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
    testWidgets('缩放 $ratio 下边框和分割线保持一个物理像素，阴影按物理尺寸绘制', (tester) async {
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: host([
            ElMenuItem(title: '刷新A'),
            ElMenuItem.divider(),
            ElMenuItem(title: '粘贴'),
          ], []),
        ),
      );
      final disabledShadows = debugDisableShadows;
      try {
        debugDisableShadows = false;
        await rightClick(tester, Offset(40.2, 32.2));
      } finally {
        debugDisableShadows = disabledShadows;
      }
      final panel = find.byWidgetPredicate(
        (w) =>
            w is ElView && w.semantics?.properties.role == SemanticsRole.menu,
      );
      final rect = tester.getRect(panel);
      final rows = find.byWidgetPredicate(
        (w) =>
            w is ElView &&
            w.semantics?.properties.role == SemanticsRole.menuItem,
      );
      final first = tester.getRect(rows.first);
      final lineY = ((first.bottom + 3) * ratio).round();
      final start = ((first.left + 9) * ratio).round();
      final end = ((first.right - 9) * ratio).round();
      final left = (rect.left * ratio).round();
      final top = (rect.top * ratio).round();
      final right = (rect.right * ratio).round();
      final bottom = (rect.bottom * ratio).round();
      final y = (rect.center.dy * ratio).round();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final samples = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          final data = (await image.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!;
          int red(int x, int y) => data.getUint8((y * image.width + x) * 4);
          return (
            left: (red(left, y), red(left + 1, y)),
            top: (red(left + 8, top), red(left + 8, top + 1)),
            right: (red(right - 1, y), red(right - 2, y)),
            bottom: (red(left + 8, bottom - 1), red(left + 8, bottom - 2)),
            line: (
              red(start - 1, lineY),
              red(start, lineY),
              red((start + end) ~/ 2, lineY),
              red(end - 1, lineY),
              red(end, lineY),
            ),
            gap: (red(start, lineY - 1), red(start, lineY + 1)),
            shadow: red(right, y),
            tail: red(right + 7, y),
          );
        } finally {
          image.dispose();
        }
      });
      // 边框内侧紧邻底色，右侧阴影在 7 个物理像素处应已接近白底。
      expect(samples!.left, (0xa0, 0xee));
      expect(samples.top, (0xa0, 0xee));
      expect(samples.right, (0xa0, 0xee));
      expect(samples.bottom, (0xa0, 0xee));
      expect(samples.line, (0xee, 0x91, 0x91, 0x91, 0xee));
      expect(samples.gap, (0xee, 0xee));
      expect(samples.shadow, lessThan(220));
      expect(samples.tail, greaterThanOrEqualTo(253));
    }, variant: windows);
  }

  testWidgets('右上角菜单默认紧贴指针，指针偏移和视口边距独立生效', (tester) async {
    final panel = find.byWidgetPredicate(
      (w) => w is ElView && w.semantics?.properties.role == SemanticsRole.menu,
    );
    const point = Offset(798, 2);
    final menus = [ElMenuItem(title: '刷新')];
    await tester.pumpWidget(host(menus, []));
    await rightClick(tester, point);
    expect(tester.getTopRight(panel), point);

    await tester.pumpWidget(
      host(
        menus,
        [],
        offset: Offset(6, 0),
        viewportPadding: EdgeInsets.only(top: 12),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopRight(panel), Offset(792, 12));
  }, variant: windows);

  testWidgets('图标和自定义前缀共用固定位置，无前缀的标题也对齐', (tester) async {
    final changes = <bool>[];
    final icon = const IconData(0x41);
    final leading = Semantics(label: '装饰', child: ElView(style: ElStyle(width: '100%', height: '100%')));
    var pressed = 0;
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '查看'),
        ElMenuItem(title: '工具', leading: icon),
        ElMenuItem(
          title: '终端',
          leading: leading,
          onPressed: () => pressed++,
        ),
      ], changes),
    );
    await rightClick(tester, Offset(100, 80));
    final labels = find.byType(ElText);
    final fontIcon = find.byWidgetPredicate(
      (w) => w is ElView && w.child == icon,
    );
    final widgetIcon = find.byWidget(leading);
    for (final prefix in [fontIcon, widgetIcon]) {
      expect(tester.getSize(prefix), Size.square(16));
      expect(tester.getTopLeft(prefix).dx, 110);
    }
    for (var i = 0; i < 3; i++) {
      expect(tester.getTopLeft(labels.at(i)).dx, 134);
    }
    expect(tester.getSemantics(labels.last).getSemanticsData().label, '终端');
    await tester.tapAt(
      tester.getCenter(widgetIcon),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(changes, [true, false]);
  }, variant: windows);

  testWidgets('右键在指针处显示菜单，禁用项保持打开，点击可用项关闭', (tester) async {
    final changes = <bool>[];
    final pressed = <String>[];
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '刷新', onPressed: () => pressed.add('刷新')),
        ElMenuItem(
          title: '粘贴快捷方式',
          disabled: true,
          onPressed: () => pressed.add('粘贴'),
        ),
      ], changes),
    );
    final labels = find.byType(ElText);
    expect(labels, findsNothing);
    await tester.tapAt(Offset(40, 40));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    await rightClick(tester, Offset(100, 80));
    expect(changes, [true]);
    expect(labels, findsNWidgets(2));
    final refresh = tester.getSemantics(labels.first).getSemanticsData();
    final paste = tester.getSemantics(labels.last).getSemanticsData();
    expect(refresh.role, SemanticsRole.menuItem);
    expect(refresh.label, '刷新');
    expect(refresh.hasAction(SemanticsAction.tap), isTrue);
    expect(paste.role, SemanticsRole.menuItem);
    expect(paste.label, '粘贴快捷方式');
    expect(paste.hasAction(SemanticsAction.tap), isFalse);
    final first = tester.getTopLeft(labels.first);
    expect(first.dx, greaterThan(100));
    expect(first.dy, greaterThan(80));
    expect(tester.getTopLeft(labels.last).dx, first.dx);
    await tester.tapAt(
      tester.getCenter(labels.last),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(changes, [true]);
    await tester.tap(labels.first);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(pressed, ['刷新']);
    expect(labels, findsNothing);
  }, variant: windows);

  testWidgets('悬停和键盘共用焦点高亮，跳过分割线和禁用项，离开后仍可 Esc 关闭', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '查看'),
        ElMenuItem.divider(),
        ElMenuItem(title: '粘贴', disabled: true),
        ElMenuItem(title: '刷新'),
      ], changes),
    );
    final mouse = await tester.startGesture(
      Offset(100, 80),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    addTearDown(mouse.removePointer);
    await mouse.up();
    await tester.pumpAndSettle();
    final rows = find.byWidgetPredicate(
      (w) =>
          w is ElView && w.semantics?.properties.role == SemanticsRole.menuItem,
    );
    void checkFocus(int? index) {
      for (var i = 0; i < 3; i++) {
        final row = rows.at(i);
        final render = tester.renderObject<ElRenderView>(row);
        expect(
          FocusManager.instance.primaryFocus?.context == tester.element(row),
          i == index,
        );
        expect(
          render.committedResolvedStyle.box.bgColor == Color(0xffffffff),
          i == index,
        );
      }
    }

    expect(rows, findsNWidgets(3));
    expect(find.byType(ElText), findsNWidgets(3));
    final divider = tester.getBottomLeft(rows.first) + Offset(40, 3.5);
    expect(
      tester.getTopLeft(rows.at(1)).dy,
      tester.getBottomLeft(rows.first).dy + 7,
    );
    checkFocus(null);
    await mouse.moveTo(tester.getCenter(rows.first));
    await tester.pumpAndSettle();
    checkFocus(0);
    await mouse.moveTo(divider);
    await tester.pumpAndSettle();
    checkFocus(null);
    await tester.tapAt(divider);
    await tester.pumpAndSettle();
    expect(changes, [true]);
    await mouse.moveTo(tester.getCenter(rows.first));
    await tester.pumpAndSettle();
    checkFocus(0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    checkFocus(2);
    await mouse.moveTo(tester.getCenter(rows.first) + Offset(1, 0));
    await tester.pumpAndSettle();
    checkFocus(0);
    await mouse.moveTo(tester.getCenter(rows.last));
    await tester.pumpAndSettle();
    checkFocus(2);
    await mouse.moveTo(tester.getCenter(rows.at(1)));
    await tester.pumpAndSettle();
    checkFocus(null);
    await mouse.moveTo(tester.getCenter(rows.first));
    await tester.pumpAndSettle();
    checkFocus(0);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    checkFocus(null);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
  }, variant: windows);

  testWidgets('方向键聚焦后按 Enter 关闭菜单并执行一次回调', (tester) async {
    final changes = <bool>[];
    var pressed = 0;
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '粘贴', disabled: true),
        ElMenuItem(
          title: '刷新',
          onPressed: () {
            expect(changes, [true, false]);
            pressed++;
          },
        ),
        ElMenuItem(title: '查看'),
      ], changes),
    );
    await rightClick(tester, Offset(100, 80));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final rows = find.byWidgetPredicate(
      (w) =>
          w is ElView && w.semantics?.properties.role == SemanticsRole.menuItem,
    );
    expect(
      FocusManager.instance.primaryFocus?.context,
      tester.element(rows.at(1)),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(pressed, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(changes, [true, false]);
    expect(rows, findsNothing);
  }, variant: windows);

  group('桌面子菜单', () {
    final changes = <bool>[];
    final pressed = <String>[];
    setUp(() {
      changes.clear();
      pressed.clear();
      IconLoader.debugReset(
        fetch: (_) async => utf8.encode(
          '<svg viewBox="0 0 16 16"><path d="M5 2L11 8L5 14Z"/></svg>',
        ),
      );
      addTearDown(IconLoader.debugReset);
    });

    final items = [
      ElMenuItem(
        title: '查看',
        onPressed: () => pressed.add('查看'),
        children: [
          ElMenuItem(title: '禁用', disabled: true),
          ElMenuItem.divider(),
          ElMenuItem(
            title: '图标',
            children: [
              ElMenuItem(
                title: '小图标',
                onPressed: () => pressed.add('小图标'),
              ),
              ElMenuItem(
                title: '大图标',
                onPressed: () => pressed.add('大图标'),
              ),
            ],
          ),
          ElMenuItem(title: '列表'),
        ],
      ),
      ElMenuItem(
        title: '排序',
        children: [ElMenuItem(title: '名称')],
      ),
      ElMenuItem(title: '刷新'),
      ElMenuItem(
        title: '不可用',
        disabled: true,
        children: [ElMenuItem(title: '不可见')],
      ),
    ];
    Finder row(String title) => find.ancestor(
      of: find.byWidgetPredicate((w) => w is ElView && w.child == title),
      matching: find.byWidgetPredicate(
        (w) =>
            w is ElView &&
            w.semantics?.properties.role == SemanticsRole.menuItem,
      ),
    );

    Rect panelRect(WidgetTester tester, String title) => tester.getRect(
      find.ancestor(
        of: row(title),
        matching: find.byWidgetPredicate(
          (w) =>
              w is ElView && w.semantics?.properties.role == SemanticsRole.menu,
        ),
      ),
    );

    testWidgets('滚轮只滚动指针所在的菜单，移到菜单外滚动才关闭', (tester) async {
      final entries = List.generate(
        40,
        (i) => ElMenuItem(title: '子项$i'),
      );
      await tester.pumpWidget(
        host([
          ElMenuItem(title: '展开', children: entries),
          for (var i = 0; i < 40; i++) ElMenuItem(title: '选项$i'),
        ], changes),
      );
      await rightClick(tester, Offset(40, 40));
      Future<void> wheel(Offset position, double dy) async {
        await tester.sendEventToBinding(
          PointerScrollEvent(position: position, scrollDelta: Offset(0, dy)),
        );
        await tester.pumpAndSettle();
      }

      final point = tester.getCenter(row('选项4'));
      await wheel(point, 60);
      expect(changes, [true]);
      expect(tester.getCenter(row('选项4')).dy, lessThan(point.dy));
      await wheel(point, -60);
      await tester.tap(row('展开'));
      await tester.pumpAndSettle();
      final child = tester.getCenter(row('子项4'));
      await wheel(child, 60);
      expect(changes, [true]);
      expect(tester.getCenter(row('子项4')).dy, lessThan(child.dy));
      expect(tester.getCenter(row('选项4')), point);
      await wheel(Offset.zero, 60);
      expect(changes, [true, false]);
    }, variant: windows);

    testWidgets('同层共用一个弹窗，切换父项后重新对齐并移除旧分支', (tester) async {
      await tester.pumpWidget(
        host([
          ...items,
          ElMenuItem(title: '撤销', shortcut: 'Ctrl+Z'),
        ], changes),
      );
      await rightClick(tester, Offset(100, 80));
      final popups = find.byType(ElPopup);
      expect(popups, findsNWidgets(2));
      final entry = tester.state<ElPopupState>(popups.last);
      await tester.tap(row('查看'));
      await tester.pumpAndSettle();
      expect(popups, findsNWidgets(3));
      expect(tester.getTopLeft(row('禁用')).dy, tester.getTopLeft(row('查看')).dy);
      await tester.tap(row('图标'));
      await tester.pumpAndSettle();
      expect(row('大图标'), findsOneWidget);
      expect(popups, findsNWidgets(3));
      await tester.tap(row('排序'));
      await tester.pumpAndSettle();
      expect(popups, findsNWidgets(2));
      expect(tester.state<ElPopupState>(popups.last), same(entry));
      expect(tester.getTopLeft(row('名称')).dy, tester.getTopLeft(row('排序')).dy);
      expect(row('图标'), findsNothing);
      expect(row('大图标'), findsNothing);
      expect(changes, [true]);
    }, variant: windows);

    testWidgets('右键菜单透传延迟，Esc 关闭后旧计时不影响下一次打开', (tester) async {
      await tester.pumpWidget(
        host(
          items,
          changes,
          hoverIntent: ElHoverIntent(openDelay: Duration(milliseconds: 400)),
        ),
      );
      await rightClick(tester, Offset(40, 40));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(row('查看')));
      await tester.pump(Duration(milliseconds: 399));
      expect(row('图标'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(changes, [true, false]);
      await rightClick(tester, Offset(380, 40));
      await tester.pump(Duration(milliseconds: 500));
      expect(row('图标'), findsNothing);
      await mouse.moveTo(tester.getCenter(row('排序')));
      await tester.pump(Duration(milliseconds: 399));
      expect(row('名称'), findsNothing);
      await tester.pump(Duration(milliseconds: 1));
      expect(row('名称'), findsOneWidget);
      expect(changes, [true, false, true]);
    }, variant: windows);

    testWidgets('悬停展开后改用键盘，立即收起旧分支，Esc 逐层关闭', (tester) async {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(row('查看')));
      await tester.pump(ElMenu.defaultHoverIntent.openDelay);
      expect(row('图标'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.context,
        tester.element(row('排序')),
      );
      expect(row('图标'), findsNothing);
      expect(row('名称'), findsNothing);
      await mouse.moveTo(tester.getCenter(row('查看')) + Offset(1, 0));
      await tester.pump(ElMenu.defaultHoverIntent.openDelay);
      expect(row('图标'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(row('图标'), findsNothing);
      expect(changes, [true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ElPopup), findsOneWidget);
      expect(changes, [true, false]);
    }, variant: windows);

    testWidgets('查看和排序快速往返时同层只有一行高亮，移出面板收起子菜单', (tester) async {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      Future<void> move(String title) async {
        await mouse.moveTo(tester.getCenter(row(title)));
        await tester.pump();
        expect(row('图标'), findsNothing);
        expect(row('名称'), findsNothing);
        for (final name in ['查看', '排序']) {
          final style = tester
              .renderObject<ElRenderView>(row(name))
              .committedResolvedStyle;
          expect(
            style.box.bgColor == Color(0xffffffff),
            name == title,
            reason: name,
          );
        }
      }

      await move('查看');
      await tester.pump(ElMenu.defaultHoverIntent.openDelay);
      expect(row('图标'), findsOneWidget);
      await move('排序');
      await move('查看');
      await move('排序');
      await tester.pump(ElMenu.defaultHoverIntent.openDelay);
      expect(row('图标'), findsNothing);
      expect(row('名称'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(row('名称'), findsNothing);
      expect(changes, [true]);
    }, variant: windows);

    testWidgets('点击父项保留父项焦点，按右方向键才进入子菜单', (tester) async {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final point = tester.getCenter(row('排序'));
      await mouse.moveTo(point);
      await tester.pump(ElMenu.defaultHoverIntent.openDelay);
      final child = tester.element(row('名称'));
      for (var i = 0; i < 2; i++) {
        await mouse.down(point);
        await tester.pump();
        expect(tester.element(row('名称')), same(child));
        await mouse.up();
        await tester.pumpAndSettle();
        expect(tester.element(row('名称')), same(child));
        expect(
          FocusManager.instance.primaryFocus?.context,
          tester.element(row('排序')),
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context,
        tester.element(row('名称')),
      );
    }, variant: windows);

    testWidgets('键盘跳过禁用项和分割线，逐层返回，Enter 只执行叶子项', (tester) async {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      Future<void> key(LogicalKeyboardKey key, String title) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(
          FocusManager.instance.primaryFocus?.context,
          tester.element(row(title)),
        );
      }

      await key(LogicalKeyboardKey.arrowDown, '查看');
      await key(LogicalKeyboardKey.arrowRight, '图标');
      expect(
        tester.widget<ElView>(row('查看')).semantics!.properties.expanded,
        isTrue,
      );
      await key(LogicalKeyboardKey.enter, '小图标');
      await key(LogicalKeyboardKey.arrowUp, '大图标');
      await key(LogicalKeyboardKey.escape, '图标');
      expect(row('大图标'), findsNothing);
      await key(LogicalKeyboardKey.arrowLeft, '查看');
      expect(row('图标'), findsNothing);
      expect(pressed, isEmpty);
      expect(changes, [true]);
      await key(LogicalKeyboardKey.enter, '图标');
      await key(LogicalKeyboardKey.arrowRight, '小图标');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(pressed, ['小图标']);
      expect(changes, [true, false]);
      expect(find.byType(ElText), findsNothing);
    }, variant: windows);

    testWidgets('移到叶子或禁用行立即收起，进入子菜单保留父项高亮，点击叶子关闭全部', (tester) async {
      const ratio = 1.75;
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = Size(800, 600) * ratio;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      Future<void> hover(String title) async {
        await mouse.moveTo(tester.getCenter(row(title)));
        await tester.pump();
        if (['查看', '排序', '图标'].contains(title)) {
          await tester.pump(ElMenu.defaultHoverIntent.openDelay);
        }
      }

      await hover('查看');
      expect(row('图标'), findsOneWidget);
      await hover('排序');
      expect(row('名称'), findsOneWidget);
      expect(row('图标'), findsNothing);
      await hover('查看');
      expect(row('图标'), findsOneWidget);
      expect(row('名称'), findsNothing);
      await hover('刷新');
      expect(row('图标'), findsNothing);
      await hover('排序');
      await hover('不可用');
      expect(row('名称'), findsNothing);
      expect(row('不可见'), findsNothing);
      await hover('查看');
      final child = panelRect(tester, '图标');
      final parent = panelRect(tester, '查看');
      expect((parent.right * ratio).round() - (child.left * ratio).round(), 6);
      await mouse.moveTo(
        Offset(child.left + 2, tester.getCenter(row('图标')).dy),
      );
      await tester.pump();
      expect(row('图标'), findsOneWidget);
      await hover('图标');
      expect(row('名称'), findsNothing);
      await hover('大图标');
      for (final title in ['查看', '图标', '大图标']) {
        expect(
          tester
              .renderObject<ElRenderView>(row(title))
              .committedResolvedStyle
              .box
              .bgColor,
          Color(0xffffffff),
        );
      }
      expect(changes, [true]);
      await mouse.down(tester.getCenter(row('大图标')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(pressed, ['大图标']);
      expect(changes, [true, false]);
      expect(find.byType(ElText), findsNothing);
    }, variant: windows);

    testWidgets('悬停展开后可用右方向键进入，移除父项时清理浮层', (tester) async {
      await tester.pumpWidget(host(items, changes));
      final mouse = await tester.startGesture(
        Offset(40, 40),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      addTearDown(mouse.removePointer);
      await mouse.up();
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getCenter(row('查看')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(row('图标'), findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.context,
        tester.element(row('查看')),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context,
        tester.element(row('图标')),
      );
      await tester.pumpWidget(host([items.last], changes));
      await tester.pumpAndSettle();
      expect(row('图标'), findsNothing);
      expect(changes, [true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
    }, variant: windows);

    testWidgets('语义点击逐层展开，叶子回调只执行一次', (tester) async {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      for (final title in ['查看', '图标', '小图标']) {
        final node = tester.getSemantics(row(title));
        expect(node.getSemanticsData().role, SemanticsRole.menuItem);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
      }
      expect(pressed, ['小图标']);
      expect(changes, [true, false]);
    }, variant: windows);

    testWidgets('右下角逐层向左展开，外部点击关闭整条菜单', (tester) async {
      await tester.pumpWidget(
        host(items, changes, viewportPadding: EdgeInsets.all(8)),
      );
      await rightClick(tester, Offset(795, 598));
      for (final (parent, child) in [('查看', '图标'), ('图标', '大图标')]) {
        await tester.tap(row(parent));
        await tester.pumpAndSettle();
        final rect = panelRect(tester, child);
        expect(rect.right - panelRect(tester, parent).left, closeTo(3.5, 0.5));
        expect(rect.bottom, lessThanOrEqualTo(592));
      }
      expect(pressed, isEmpty);
      expect(changes, [true]);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      expect(find.byType(ElText), findsNothing);
    }, variant: windows);
  });

  testWidgets('通过无障碍点击菜单项也关闭菜单并调用 onPressed', (tester) async {
    final changes = <bool>[];
    var pressed = 0;
    await tester.pumpWidget(
      host([
        ElMenuItem(title: '刷新', onPressed: () => pressed++),
      ], changes),
    );
    await rightClick(tester, Offset(100, 80));
    final row = tester.getSemantics(find.byType(ElText));
    row.owner!.performAction(row.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(pressed, 1);
    expect(changes, [true, false]);
  }, variant: windows);

  testWidgets(
    '菜单打开后才启用语义时，菜单和每一行的边界与实际布局一致',
    (tester) async {
      await tester.pumpWidget(
        host([
          ElMenuItem(title: '刷新'),
          ElMenuItem.divider(),
          ElMenuItem(title: '粘贴快捷方式', disabled: true),
        ], []),
      );
      await rightClick(tester, Offset(100, 80));
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpAndSettle();
        Rect bounds(SemanticsNode node) {
          var rect = node.rect;
          for (SemanticsNode? n = node; n != null; n = n.parent) {
            if (n.transform case final transform?) {
              rect = MatrixUtils.transformRect(transform, rect);
            }
          }
          // 根语义节点使用物理像素，getRect 返回逻辑像素。
          final scale = tester.view.devicePixelRatio;
          return (rect.topLeft / scale) & (rect.size / scale);
        }

        final panel = find.byWidgetPredicate(
          (w) =>
              w is ElView && w.semantics?.properties.role == SemanticsRole.menu,
        );
        final rows = find.byWidgetPredicate(
          (w) =>
              w is ElView &&
              w.semantics?.properties.role == SemanticsRole.menuItem,
        );
        final labels = find.byType(ElText);
        void checkBounds() {
          expect(rows, findsNWidgets(2));
          for (var i = 0; i < 2; i++) {
            final row = tester.getSemantics(labels.at(i));
            final rect = tester.getRect(rows.at(i));
            expect(bounds(row), rect);
            SemanticsNode? menu;
            // Windows 从根节点逐层命中，祖先边界也必须覆盖菜单项。
            for (
              var n = row.traversalParent;
              n != null;
              n = n.traversalParent
            ) {
              expect(
                bounds(n).contains(rect.center),
                isTrue,
                reason: '语义节点 ${n.id} 未覆盖第 ${i + 1} 行',
              );
              if (n.getSemanticsData().role == SemanticsRole.menu) menu = n;
            }
            expect(bounds(menu!), tester.getRect(panel));
          }
        }

        checkBounds();
        await rightClick(tester, Offset(790, 590));
        checkBounds();
      } finally {
        handle.dispose();
      }
    },
    semanticsEnabled: false,
    variant: windows,
  );

  testWidgets('空菜单不打开，靠近右下角时菜单翻转并支持 Esc 关闭', (tester) async {
    final changes = <bool>[];
    for (final items in [null, <ElMenuItem>[]]) {
      await tester.pumpWidget(host(items, changes));
      await rightClick(tester, Offset(40, 40));
      expect(changes, isEmpty);
    }
    await tester.pumpWidget(host([ElMenuItem(title: '查看')], changes));
    final anchor = Offset(790, 590);
    await rightClick(tester, anchor);
    final edge = tester.getBottomRight(find.byType(ElText));
    expect(edge.dx, lessThan(anchor.dx));
    expect(edge.dy, lessThan(anchor.dy));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
  }, variant: windows);
}
