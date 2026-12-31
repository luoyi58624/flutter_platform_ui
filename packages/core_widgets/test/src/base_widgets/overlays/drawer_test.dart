import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const panel = SizedBox.expand(key: ValueKey('panel'));
  final sheet = find.byWidget(panel);
  final origin = GlobalKey();

  Future<BuildContext> mount(WidgetTester tester, {VoidCallback? onTap}) async {
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Div(
            style: const Style(vars: {#drawerWidth: 225.0}),
            event: Event(onTap: (_) => onTap?.call()),
            child: SizedBox.expand(key: origin),
          ),
        ),
      ),
    );
    return origin.currentContext!;
  }

  testWidgets('抽屉默认白底，只有宽度的样式保留透明命中和整高布局', (tester) async {
    final context = await mount(tester);
    for (final style in const <Style?>[null, .new(width: 225)]) {
      final result = Drawer.show<void>(context, style: style, child: panel);
      await tester.pumpAndSettle();
      final surface = find.ancestor(of: sheet, matching: find.byType(Div)).first;
      expect(tester.widget<Div>(surface).style?.bgColor, Color(style == null ? 0xffffffff : 0x00000000));
      expect(tester.getSize(sheet).height, 600);
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      await result;
    }
  });

  testWidgets('局部变量不跨路由，实例样式决定尺寸和底色，pop 返回值', (tester) async {
    final context = await mount(tester);
    expect(Div.of(context).getVar<double>(#drawerWidth), 225);
    for (final override in [false, true]) {
      final result = Drawer.show<int>(
        context,
        style: override
            ? const Style(width: '40%', bgColor: Color(0xff56789a))
            : const Style(width: 225, bgColor: Color(0xff123456)),
        child: panel,
      );
      await tester.pumpAndSettle();
      expect(Div.of(tester.element(sheet)).getVar<double>(#drawerWidth), isNull);
      expect(tester.getSize(sheet), Size(override ? 320 : 225, 600));
      expect(
        find.ancestor(
          of: sheet,
          matching: find.byWidgetPredicate(
            (w) => w is Div && w.style?.bgColor == Color(override ? 0xff56789a : 0xff123456),
          ),
        ),
        findsOneWidget,
      );
      await tester.tapAt(tester.getCenter(sheet));
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      Navigator.of(tester.element(sheet)).pop(42);
      await tester.pumpAndSettle();
      expect(await result, 42);
    }
  });

  testWidgets('状态栏按抽屉和遮罩的实际对比度选图标，表面变量不重复合成', (tester) async {
    const clear = Color(0x00000000);
    const white = Color(0xffffffff);
    const darkPage = Color(0xff181818);
    final issues = <String>[];
    for (final (page, mask, fill, current, icons) in <(Color, Color, Color, Color?, Brightness)>[
      (white, clear, const Color(0xff999999), null, .dark),
      (white, clear, const Color(0xff757575), null, .light),
      (white, clear, const Color(0xff767676), null, .dark),
      (white, const Color(0x99000000), const Color(0x33000000), null, .light),
      (darkPage, const Color(0xaafff8ee), const Color(0x44000000), null, .dark),
      (darkPage, clear, clear, null, .light),
      // 面板提供的是遮罩和底色已经合成的 #777777，再叠一次底色就会误选白图标。
      (white, const Color(0x80000000), const Color(0x10000000), const Color(0xff777777), .dark),
      // 明确声明的实际表面色优先于页面回退色。
      (white, clear, clear, darkPage, .light),
    ]) {
      await tester.pumpWidget(
        ElTestApp(
          builder: (_, navigator) => Div(
            style: .new(bgColor: page, vars: {Tokens.currentBgColor: page}),
            child: navigator,
          ),
          home: SizedBox.expand(key: origin),
        ),
      );
      final result = Drawer.show<void>(
        origin.currentContext!,
        modalColor: mask,
        placement: .up,
        style: Style(height: 300, bgColor: fill, vars: {Tokens.currentBgColor: ?current}),
        child: panel,
      );
      await tester.pumpAndSettle();
      final region = find.ancestor(of: sheet, matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>));
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(region).value;
      final brightness = icons == .dark ? Brightness.light : Brightness.dark;
      if (overlay.statusBarIconBrightness != icons || overlay.statusBarBrightness != brightness) {
        issues.add('页面 $page，遮罩 $mask，底色 $fill，表面 $current：期望 $icons，实际 ${overlay.statusBarIconBrightness}');
      }
      expect(overlay.statusBarColor, clear);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
      await result;
    }
    expect(issues, isEmpty);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('从局部 RTL 区域打开时，抽屉内容从右排起而物理左侧停靠与关闭方向不变', (tester) async {
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Directionality(
            textDirection: .rtl,
            child: SizedBox.expand(key: origin),
          ),
        ),
      ),
    );
    const first = SizedBox(width: 32, height: 32);
    final result = Drawer.show<void>(
      origin.currentContext!,
      placement: .left,
      style: const Style(width: 220),
      child: const Row(children: [first]),
    );
    await tester.pumpAndSettle();
    final item = find.byWidget(first);
    expect(Directionality.of(tester.element(item)), TextDirection.rtl);
    expect(tester.getTopRight(item).dx, 220);
    await tester.dragFrom(tester.getCenter(item), const Offset(-170, 0));
    await tester.pumpAndSettle();
    expect(item, findsNothing);
    await result;
  });

  testWidgets('四边按物理方向停靠，取消拖动回弹，向外拖过半程关闭', (tester) async {
    const home = SizedBox.expand(key: ValueKey('home'));
    await tester.pumpWidget(const App(child: ElTestApp(home: home)));
    final context = tester.element(find.byWidget(home));
    for (final edge in AxisDirection.values) {
      final result = Drawer.show<void>(
        context,
        placement: edge,
        style: edge.isHorizontal ? const Style(width: '25%') : const Style(height: '50%'),
        child: panel,
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(sheet);
      expect(rect, switch (edge) {
        .left => const Rect.fromLTWH(0, 0, 200, 600),
        .right => const Rect.fromLTWH(600, 0, 200, 600),
        .up => const Rect.fromLTWH(0, 0, 800, 300),
        .down => const Rect.fromLTWH(0, 300, 800, 300),
      });
      final direction = Offset(edge.toAlignment.x, edge.toAlignment.y);
      for (final cancel in [true, false]) {
        final drag = await tester.startGesture(rect.center);
        await drag.moveBy(direction * 30);
        await drag.moveBy(direction * 170);
        await tester.pump();
        expect((tester.getCenter(sheet) - rect.center).distance, greaterThan(150));
        if (cancel) {
          await drag.cancel();
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet), rect);
        } else {
          await drag.up();
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);
        }
      }
      await result;
    }
  });

  testWidgets('鼠标从面板或遮罩拖起都不移动抽屉，手指回弹后鼠标仍能点遮罩关闭', (tester) async {
    Drawer.show<void>(await mount(tester), style: const .new(width: 240), child: panel);
    await tester.pumpAndSettle();
    final rect = tester.getRect(sheet);
    const mask = Offset(150, 300);
    for (final start in [rect.center, mask]) {
      final mouse = await tester.startGesture(start, kind: .mouse);
      await mouse.moveBy(const .new(24, 0));
      await mouse.moveBy(const .new(70, 0));
      await tester.pump();
      expect(tester.getRect(sheet), rect);
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet), rect);
    }
    final finger = await tester.startGesture(mask);
    await finger.moveBy(const .new(24, 0));
    await finger.moveBy(const .new(70, 0));
    await tester.pump();
    expect(tester.getRect(sheet).left, greaterThan(rect.left));
    await finger.cancel();
    await tester.pumpAndSettle();
    await tester.tapAt(mask, kind: .mouse);
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('列表单独启用鼠标拖动，滚到边界也不能带动抽屉；触控板同理', (tester) async {
    Drawer.show<void>(
      await mount(tester),
      placement: .down,
      nestedScrollMode: .continuous,
      style: const .new(height: 300),
      child: Scroll(
        scrollBehavior: const ScrollBehavior().copyWith(dragDevices: {.touch, .mouse, .trackpad}),
        physics: .clamp,
        initialPixels: 20,
        children: const [SizedBox(width: double.infinity, height: 1200)],
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byType(Scroll);
    final state = tester.state<ScrollState>(list);
    final mouse = await tester.startGesture(tester.getCenter(list), kind: .mouse);
    await mouse.moveBy(const .new(0, 30));
    await mouse.moveBy(const .new(0, 100));
    await tester.pump();
    expect(state.offset, 0);
    expect(tester.getTopLeft(list).dy, 300);
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    await tester.trackpadFling(list, const .new(0, 220), 1000);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(list).dy, 300);
  });

  testWidgets('不可关闭时阻止遮罩、系统返回和拖动，显式 pop 仍然有效', (tester) async {
    final context = await mount(tester);
    final result = Drawer.show<String>(context, style: const Style(width: 225), dismissible: false, child: panel);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    await tester.binding.handlePopRoute();
    await tester.dragFrom(tester.getCenter(sheet), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    Navigator.of(context).pop('ok');
    await tester.pumpAndSettle();
    expect(await result, 'ok');
  });

  testWidgets('遮罩可独立穿透，穿透时只允许面板内起拖', (tester) async {
    var taps = 0;
    final context = await mount(tester, onTap: () => taps++);
    for (final pass in [true, false]) {
      final before = taps;
      final result = Drawer.show<int>(context, style: const Style(width: 225), ignoreModalPointer: pass, child: panel);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(100, 100));
      await tester.pumpAndSettle();
      expect(taps - before, pass ? 1 : 0, reason: 'pass = $pass');
      if (pass) {
        await tester.dragFrom(const Offset(100, 100), const Offset(200, 0));
        await tester.pumpAndSettle();
        expect(sheet, findsOneWidget);
        await tester.dragFrom(tester.getCenter(sheet), const Offset(200, 0));
        await tester.pumpAndSettle();
      }
      expect(sheet, findsNothing);
      expect(await result, isNull);
    }
  });

  for (final mode in DrawerScrollMode.values) {
    testWidgets('同一根手指在抽屉与列表之间交接位移：${mode.name}', (tester) async {
      const home = SizedBox.expand(key: ValueKey('home'));
      await tester.pumpWidget(const App(child: ElTestApp(home: home)));
      final controller = GlobalKey<ScrollState>();
      Drawer.show<void>(
        tester.element(find.byWidget(home)),
        placement: .down,
        nestedScrollMode: mode,
        style: const Style(height: 300),
        child: Scroll(
          initialPixels: 20,
          key: controller,
          physics: .clamp,
          children: const [SizedBox(width: double.infinity, height: 1200)],
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(Scroll);
      Future<void> move(TestGesture gesture, double delta, double displacement, double offset) async {
        await gesture.moveBy(Offset(0, delta));
        await tester.pump();
        expect(tester.getTopLeft(list).dy, closeTo(300 + displacement, .01), reason: '拖动 $delta 后的面板位置');
        expect(controller.currentState!.offset, closeTo(offset, .01), reason: '拖动 $delta 后的列表位置');
      }

      // 列表先到顶，只有双向连续模式才把本次拖动的余量交给抽屉。
      var drag = await tester.startGesture(tester.getCenter(list));
      await move(drag, 25, 0, 20); // 第一笔越过识别阈值，不补偿起手位移。
      await move(drag, 50, mode == .continuous ? 30 : 0, 0);
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(list).dy, 300);

      // 从顶部重新起手，先拖动抽屉，再上推超过全开位置并折返。
      drag = await tester.startGesture(tester.getCenter(list));
      await move(drag, 25, 0, 0);
      await move(drag, 40, 40, 0);
      await move(drag, -70, 0, mode == .locked ? 0 : 30);
      await move(drag, 50, switch (mode) {
        .locked => 50,
        .continuous => 20,
        .expandThenScroll => 0,
      }, 0);
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(list).dy, 300);
    });
  }

  testWidgets('右侧抽屉中的反向横向列表在最大偏移处起拖，向右移动面板', (tester) async {
    final context = await mount(tester);
    final controller = GlobalKey<ScrollState>();
    Drawer.show<void>(
      context,
      child: Scroll(
        scrollAxis: .horizontal,
        reverse: true,
        key: controller,
        physics: .clamp,
        children: const [SizedBox(width: 1200)],
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byType(Scroll);
    final start = tester.getTopLeft(list);
    controller.currentState!.jumpTo(controller.currentState!.maxScrollExtent);
    await tester.pump();
    final drag = await tester.startGesture(tester.getCenter(list));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(tester.getTopLeft(list).dx, closeTo(start.dx + 60, .01));
    expect(controller.currentState!.offset, controller.currentState!.maxScrollExtent);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(list), start);
  });

  testWidgets('键盘弹出后重新计算抽屉百分比高度', (tester) async {
    const home = SizedBox.expand(key: ValueKey('home'));
    await tester.pumpWidget(const App(child: ElTestApp(home: home)));
    Drawer.show<void>(
      tester.element(find.byWidget(home)),
      placement: .down,
      style: const Style(height: '50%'),
      child: panel,
    );
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding(bottom: 200 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(sheet), const Rect.fromLTWH(0, 200, 800, 200));
  });
}
