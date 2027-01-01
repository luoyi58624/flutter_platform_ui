import 'package:core_widgets/style.dart' show PlatformMenuStyle;
import 'package:core_widgets/cores.dart' as core show Scroll;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  final menus = find.byType(Menu);
  Finder label(String title) => find.byWidgetPredicate((w) => w is Text && w.data == title);
  Finder row(String title) => find
      .ancestor(of: label(title), matching: find.byWidgetPredicate((w) => w is Div && w.event?.onTap != null))
      .first;

  Future<PopupState> open(WidgetTester tester, List<MenuItem> items, {Offset at = const Offset(100, 80)}) async {
    final popup = GlobalKey<PopupState>();
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, child) => child!,
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          home: ContextMenu(
            // 这组几何断言针对紧凑的 156 宽移动平台样式。
            style: PlatformMenuStyle.resolve(),
            popupKey: popup,
            menus: items,
            viewportPadding: const EdgeInsets.all(12),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    popup.currentState!.open(position: at);
    await tester.pumpAndSettle();
    return popup.currentState!;
  }

  // 在 360 宽的屏幕上，258 处的触点会让 156 宽的菜单向左翻转，最终正好居中。
  for (final (side, x, anchor) in [
    ('左侧', 62.0, Alignment.topLeft),
    ('居中', 258.0, Alignment.topCenter),
    ('右侧', 298.0, Alignment.topRight),
  ]) {
    testWidgets('$side菜单按面板位置缩放，变宽的子菜单展开和收回始终对齐同一锚点', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.reset);
      await open(tester, const [
        MenuItem(title: '打开'),
        MenuItem(
          title: '更多',
          submenuStyle: MenuStyle(style: Style(width: 210)),
          children: [
            MenuItem(
              title: '其他',
              submenuStyle: MenuStyle(style: Style(width: 180)),
              children: [MenuItem(title: '选择应用')],
            ),
          ],
        ),
      ], at: Offset(x, 80));
      final parent = tester.getRect(row('打开'));
      final fixed = anchor.withinRect(parent).dx;
      if (anchor == Alignment.topCenter) expect(fixed, closeTo(180, .01));

      void checkAlignment() {
        final scaled = tester.getRect(row('打开'));
        final child = tester.getRect(menus.last);
        expect(scaled.width, lessThan(parent.width));
        expect(anchor.withinRect(scaled).dx, closeTo(fixed, .01));
        expect(anchor.withinRect(child).dx, closeTo(fixed, .01));
      }

      await tester.tap(label('更多'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      checkAlignment();
      await tester.pumpAndSettle();
      expect(tester.getSize(menus.last).width, 210);
      checkAlignment();
      // 二级菜单变宽后若重新分档，两侧都会被判为居中。第三级仍应沿用根菜单的锚点。
      await tester.tap(label('其他'));
      await tester.pumpAndSettle();
      expect(tester.getSize(menus.last).width, 180);
      checkAlignment();
      await tester.tap(label('其他'));
      await tester.pumpAndSettle();
      await tester.tap(label('更多'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      checkAlignment();
      await tester.pumpAndSettle();
      expect(tester.getRect(row('打开')), parent);
    }, variant: phones);
  }

  testWidgets('执行深层子命令时整组保持尺寸淡出，不先回退父菜单，也不再接受输入', (tester) async {
    var calls = 0;
    final popup = await open(tester, [
      const MenuItem(title: '打开'),
      MenuItem(
        title: '打开方式',
        children: [
          const MenuItem(title: '预览'),
          MenuItem(
            title: '其他',
            children: [MenuItem(title: '选择应用', onPressed: () => calls++)],
          ),
        ],
      ),
    ]);
    for (final title in ['打开方式', '其他']) {
      await tester.tap(label(title));
      await tester.pumpAndSettle();
    }
    List<Rect> rects() => [
      for (final title in ['打开', '打开方式', '其他', '选择应用']) tester.getRect(row(title)),
    ];
    final before = rects();
    await tester.tap(label('选择应用'));
    await tester.pump();
    expect(popup.isOpen, isFalse);
    expect(calls, 1);
    expect(menus, findsNWidgets(3));
    expect(rects(), before);
    await tester.pump(const Duration(milliseconds: 100));
    expect(rects(), before);
    expect(label('选择应用').hitTestable(), findsNothing);
    for (final menu in [menus.at(1), menus.last]) {
      final fade = find.ancestor(of: menu, matching: find.byType(FadeTransition)).first;
      expect(tester.widget<FadeTransition>(fade).opacity.value, closeTo(Curves.ease.transform(.5), .01));
    }
    await tester.tapAt(before.last.center);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(menus, findsNothing);
  }, variant: phones);

  testWidgets('展开中选中命令时定格当前帧，退场中重开从完整根菜单开始', (tester) async {
    final popup = await open(tester, const [
      MenuItem(title: '打开'),
      MenuItem(
        title: '更多',
        children: [
          MenuItem(title: '预览'),
          MenuItem(title: '编辑器'),
        ],
      ),
    ]);
    final parent = tester.getRect(row('打开'));
    await tester.tap(label('更多'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final scaled = tester.getRect(row('打开'));
    final child = tester.getRect(menus.last);
    expect(scaled.width, lessThan(parent.width));
    await tester.tap(label('预览'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(popup.isOpen, isFalse);
    expect(tester.getRect(row('打开')), scaled);
    expect(tester.getRect(menus.last), child);
    popup.open(position: const Offset(100, 80));
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
    expect(tester.getRect(row('打开')), parent);
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    expect(label('预览'), findsOneWidget);
    popup.close(immediate: true);
    await tester.pump();
    expect(menus, findsNothing);
  }, variant: phones);

  testWidgets('父行原地变成卡片首行，展开时不重复标题，点击露出的同级命令只返回', (tester) async {
    var calls = 0;
    await open(tester, [
      MenuItem(title: '打开', onPressed: () => calls++),
      const MenuItem(
        title: '打开方式',
        children: [
          MenuItem(title: '预览'),
          MenuItem(title: '编辑器'),
        ],
      ),
    ]);
    final trigger = tester.getRect(row('打开方式'));
    final title = tester.element(label('打开方式'));
    final parent = tester.getRect(row('打开'));
    await tester.tap(label('打开方式'));
    await tester.pump();
    expect(tester.getRect(menus.last), trigger);
    expect(tester.element(label('打开方式')), same(title));
    await tester.pump(const Duration(milliseconds: 80));
    final halfway = tester.getRect(row('打开'));
    final opening = tester.getRect(menus.last);
    expect(halfway.width, lessThan(parent.width));
    await tester.pumpAndSettle();
    expect(tester.getRect(row('打开')).width, lessThan(halfway.width));
    final child = tester.getRect(menus.last);
    expect(opening.height, inExclusiveRange(trigger.height, child.height));
    expect(opening.top, inExclusiveRange(child.top, trigger.top));
    expect(child.width, trigger.width);
    expect(tester.getSize(row('打开方式')).width, child.width);
    expect(tester.getSize(row('预览')).width, child.width);
    expect(tester.getRect(row('打开方式')).top, child.top);
    expect(tester.getTopLeft(row('预览')).dy, greaterThan(tester.getBottomRight(row('打开方式')).dy));
    expect(child.center.dx, closeTo(trigger.center.dx, .01));
    await tester.tapAt(tester.getCenter(label('打开')));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(menus, findsOneWidget);
    expect(tester.element(label('打开方式')), same(title));
    expect(tester.getRect(row('打开')), parent);
    await tester.tap(label('打开'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(menus, findsNothing);
  }, variant: phones);

  testWidgets('点击首行收回再中途重开，图标和标题始终只有一份，父命令不执行', (tester) async {
    var calls = 0;
    final icon = GlobalKey();
    await open(tester, [
      const MenuItem(title: '编辑'),
      MenuItem(
        title: '排序',
        leading: SizedBox.square(key: icon, dimension: 16),
        onPressed: () => calls++,
        children: const [
          MenuItem(title: '修改时间'),
          MenuItem(title: '大小'),
        ],
      ),
    ]);
    final original = tester.getRect(row('排序'));
    final identity = icon.currentContext;
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    final full = tester.getRect(menus.last);
    expect(icon.currentContext, same(identity));
    await tester.tap(label('排序'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final closing = tester.getRect(menus.last);
    expect(closing.height, inExclusiveRange(original.height, full.height));
    expect(closing.top, inExclusiveRange(full.top, original.top));
    expect(icon.currentContext, same(identity));
    await tester.tapAt(original.center);
    await tester.pumpAndSettle();
    expect(menus, findsNWidgets(2));
    expect(tester.getRect(menus.last), full);
    expect(icon.currentContext, same(identity));
    await tester.tap(label('排序'));
    await tester.pumpAndSettle();
    expect(tester.getRect(row('排序')), original);
    expect(icon.currentContext, same(identity));
    expect(calls, 0);
  }, variant: phones);

  testWidgets('靠近右下角时父项随前景卡片上移，显式宽度和边距生效', (tester) async {
    await open(tester, const [
      MenuItem(title: '打开'),
      MenuItem(
        title: '更多',
        submenuStyle: MenuStyle(style: Style(width: 210)),
        children: [
          MenuItem(title: '预览'),
          MenuItem(title: '编辑器'),
          MenuItem(title: '其他'),
        ],
      ),
    ], at: const Offset(788, 588));
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    final child = tester.getRect(menus.last);
    final trigger = tester.getRect(row('更多'));
    expect(child.top, lessThan(tester.getTopLeft(row('打开')).dy));
    expect(trigger.top, child.top);
    expect(child.bottom, closeTo(588, .01));
    expect(child.width, 210);
    expect(child.right, closeTo(788, .01));
    await tester.tapAt(const Offset(795, 595));
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
    await tester.tapAt(const Offset(795, 595));
    await tester.pumpAndSettle();
    expect(menus, findsNothing);
  }, variant: phones);

  testWidgets('超长子菜单固定父项在顶部，子命令独立滚动，点击首行收回', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.reset);
    await open(tester, [
      MenuItem(
        title: '打开方式',
        children: [for (var i = 0; i < 24; i++) MenuItem(title: '应用 $i')],
      ),
      const MenuItem(title: '删除'),
    ], at: const Offset(12, 12));
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    final child = tester.getRect(menus.last);
    final parent = tester.getRect(row('打开方式'));
    expect(child.top, parent.top);
    expect(child.bottom, closeTo(468, .01));
    final before = tester.getTopLeft(label('应用 0'));
    await tester.drag(find.byType(core.Scroll).last, const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(label('应用 0')).dy, lessThan(before.dy));
    expect(tester.getRect(row('打开方式')), parent);
    await tester.tapAt(parent.center);
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
  }, variant: phones);

  testWidgets('多层菜单按外部、系统返回和 Esc 均只退出最上层', (tester) async {
    await open(tester, const [
      MenuItem(
        title: '打开方式',
        children: [
          MenuItem(
            title: '其他',
            children: [MenuItem(title: '选择应用')],
          ),
        ],
      ),
    ]);
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    expect(tester.getRect(row('打开方式')).top, tester.getRect(menus.last).top);
    for (final back in [
      () => tester.tap(label('其他')),
      () => tester.tapAt(const Offset(20, 20)),
      tester.binding.handlePopRoute,
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      await tester.tap(label('其他'));
      await tester.pumpAndSettle();
      expect(menus, findsNWidgets(3));
      expect(tester.getRect(row('其他')).top, tester.getRect(menus.last).top);
      await back();
      await tester.pumpAndSettle();
      expect(menus, findsNWidgets(2));
      expect(label('选择应用'), findsNothing);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
  }, variant: phones);

  testWidgets('触屏设备外接鼠标移入分支不自动展开，按回车仍能进入子菜单', (tester) async {
    await open(tester, const [
      MenuItem(
        title: '更多',
        children: [MenuItem(title: '选项')],
      ),
    ]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(label('更多')));
    await tester.pump(Menu.defaultHoverIntent.openDelay);
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(label('选项'), findsOneWidget);
  }, variant: phones);

  testWidgets('长列表返回后保留原滚动位置', (tester) async {
    await open(tester, [
      for (var i = 0; i < 20; i++) MenuItem(title: '命令 $i'),
      const MenuItem(
        title: '更多',
        children: [MenuItem(title: '选项')],
      ),
    ]);
    await tester.drag(find.byType(core.Scroll), const Offset(0, -420));
    await tester.pumpAndSettle();
    final before = tester.getCenter(label('更多'));
    await tester.tap(label('更多'));
    await tester.pumpAndSettle();
    expect(label('选项'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(menus, findsOneWidget);
    expect(tester.getCenter(label('更多')), before);
  }, variant: phones);

  testWidgets('子菜单禁用项不会触发返回，减少动态效果时开合立即完成', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, const [
      MenuItem(
        title: '更多',
        children: [
          MenuItem(title: '不可用', disabled: true),
          MenuItem(title: '其他'),
        ],
      ),
    ]);
    final before = tester.getTopLeft(row('更多'));
    await tester.tap(label('更多'));
    await tester.pump();
    expect(tester.getTopLeft(row('更多')), before);
    expect(tester.getRect(menus.last).contains(tester.getCenter(label('其他'))), isTrue);
    await tester.tapAt(tester.getCenter(label('不可用')));
    await tester.pumpAndSettle();
    expect(menus, findsNWidgets(2));
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(menus, findsOneWidget);
    expect(tester.getTopLeft(row('更多')), before);
  }, variant: phones);
}
