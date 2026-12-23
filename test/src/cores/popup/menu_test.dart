import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const panel = ValueKey('panel');
const target = ValueKey('target');

Widget host({
  required GlobalKey<ElPopupState> key,
  Set<ElPopupTrigger> triggers = const {},
  ElPopupTransition? transition,
  WidgetBuilder? builder,
  Widget? child,
  ElHoverIntent hoverIntent = const ElHoverIntent(),
  ElLongPressIntent longPressIntent = const ElLongPressIntent(),
}) => WidgetsApp(
  color: const Color(0xffffffff),
  pageRouteBuilder: <T>(settings, builder) =>
      PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
  home: ElView(
    style: ElStyle(alignment: Alignment.topLeft),
    child: ElPopup.pointer(
      key: key,
      triggers: triggers,
      transition: transition,
      hoverIntent: hoverIntent,
      longPressIntent: longPressIntent,
      builder: builder ?? (_) => const ElView(key: panel, style: ElStyle(width: 120, height: 80)),
      child: child ?? const ElView(key: target, style: ElStyle(width: 200, height: 100)),
    ),
  ),
);

void main() {
  testWidgets('子视图 preventDefault 可以阻止菜单的默认触发', (tester) async {
    for (final trigger in [ElPopupTrigger.click, ElPopupTrigger.pointerDown, ElPopupTrigger.rightClick]) {
      final key = GlobalKey<ElPopupState>();
      await tester.pumpWidget(
        host(
          key: key,
          triggers: {trigger},
          child: ElView(
            event: ElEvent(
              onPointerDown: (event) => event.preventDefault(),
              onTap: (event) => event.preventDefault(),
              onSecondaryTapDown: (event) => event.preventDefault(),
            ),
            child: const ElView(style: ElStyle(width: 200, height: 100)),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        const Offset(40, 30),
        kind: PointerDeviceKind.mouse,
        buttons: trigger == ElPopupTrigger.rightClick ? kSecondaryMouseButton : kPrimaryMouseButton,
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(key.currentState!.isOpen, isFalse, reason: '$trigger 应尊重子视图的 preventDefault');
    }
  });

  testWidgets('嵌套右键触发只打开内层菜单，不被外层重复处理', (tester) async {
    final outer = GlobalKey<ElPopupState>();
    final inner = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(pageBuilder: (context, _, _) => builder(context)),
        home: ElView(
          style: ElStyle(alignment: Alignment.topLeft),
          child: ElPopup.pointer(
            key: outer,
            triggers: const {ElPopupTrigger.rightClick},
            builder: (_) => const ElView(style: ElStyle(width: 120, height: 80)),
            child: ElPopup.pointer(
              key: inner,
              triggers: const {ElPopupTrigger.rightClick},
              builder: (_) => const ElView(key: panel, style: ElStyle(width: 120, height: 80)),
              child: const ElView(style: ElStyle(width: 200, height: 100)),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      const Offset(40, 30),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    expect(inner.currentState!.isOpen, isTrue);
    expect(outer.currentState!.isOpen, isFalse);
    await gesture.up();
    await tester.pump();
  });

  testWidgets('点击、按下、右键在指针位置打开，打开事件不关闭自身', (tester) async {
    for (final trigger in [ElPopupTrigger.click, ElPopupTrigger.pointerDown, ElPopupTrigger.rightClick]) {
      final key = GlobalKey<ElPopupState>();
      await tester.pumpWidget(host(key: key, triggers: {trigger}));
      final gesture = await tester.startGesture(
        const Offset(40, 30),
        kind: PointerDeviceKind.mouse,
        buttons: trigger == ElPopupTrigger.rightClick ? kSecondaryMouseButton : kPrimaryMouseButton,
      );
      await tester.pump();
      expect(key.currentState!.isOpen, trigger != ElPopupTrigger.click);
      await gesture.up();
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(panel)), const Offset(40, 30));
      key.currentState!.close();
      await tester.pump();
    }
  });

  testWidgets('悬停延迟读取最新位置，离开取消等待', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(host(key: key, triggers: {ElPopupTrigger.hover}));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(300, 300));
    await mouse.moveTo(const Offset(20, 20));
    await tester.pump(const Duration(milliseconds: 100));
    await mouse.moveTo(const Offset(90, 50));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.byKey(panel)), const Offset(90, 50));
    key.currentState!.close();
    await tester.pump();
    await mouse.moveTo(const Offset(300, 300));
    await mouse.moveTo(const Offset(20, 20));
    await mouse.moveTo(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(panel), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('固定坐标，边缘翻转，超大内容限制在视口内', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(host(key: key));
    key.currentState!.open(position: const Offset(790, 590));
    await tester.pump();
    expect(tester.getRect(find.byKey(panel)), const Rect.fromLTWH(670, 510, 120, 80));
    key.currentState!.close();
    await tester.pump();
    await tester.pumpWidget(
      host(
        key: key,
        builder: (_) => const ElView(key: panel, style: ElStyle(width: 2000, height: 2000)),
      ),
    );
    key.currentState!.open(position: const Offset(400, 300));
    await tester.pump();
    expect(tester.getRect(find.byKey(panel)), const Rect.fromLTWH(0, 0, 800, 600));
  });

  testWidgets('动画包住内容，关闭立即失去交互，退场结束销毁', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        transition: const .slide(duration: Duration(milliseconds: 100)),
      ),
    );
    key.currentState!.open(position: const Offset(300, 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    key.currentState!.close();
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    expect(find.byKey(panel), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump();
    expect(find.byKey(panel), findsNothing);
  });

  testWidgets('不接管选中关闭，内容自行调用 of 关闭', (tester) async {
    final key = GlobalKey<ElPopupState>();
    var calls = 0;
    var shouldClose = false;
    await tester.pumpWidget(
      host(
        key: key,
        builder: (context) => ElView(
          event: ElEvent(
            onTap: (_) {
              calls++;
              if (shouldClose) ElPopup.of(context).close();
            },
          ),
          child: const ElView(
            style: ElStyle(bgColor: Color(0xffffffff)),
            child: ElView(key: panel, style: ElStyle(width: 120, height: 80)),
          ),
        ),
      ),
    );
    key.currentState!.open(position: const Offset(300, 200));
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(350, 230));
    expect(key.currentState!.isOpen, isTrue);
    expect(calls, 0);
    await gesture.up();
    await tester.pump();
    expect(calls, 1);
    expect(key.currentState!.isOpen, isTrue);
    shouldClose = true;
    await tester.tapAt(const Offset(350, 230));
    await tester.pump();
    expect(calls, 2);
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('指针模式支持指定鼠标长按、移动容差和松手即关闭', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        triggers: const {.longPress},
        longPressIntent: const ElLongPressIntent(
          devices: {.mouse},
          openDelay: Duration(milliseconds: 120),
          cancelDistance: 40,
          startTimerOnRelease: true,
          showDuration: Duration.zero,
        ),
      ),
    );
    const point = Offset(40, 30);
    await tester.longPressAt(point);
    expect(key.currentState!.isOpen, isFalse);
    final mouse = await tester.startGesture(point, kind: .mouse);
    await mouse.moveBy(const Offset(25, 0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getTopLeft(find.byKey(panel)), point);
    await mouse.up();
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('长按在延迟后打开，提前释放和鼠标长按不打开', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(host(key: key, triggers: {ElPopupTrigger.longPress}));
    final short = await tester.startGesture(const Offset(40, 30));
    await tester.pump(const Duration(milliseconds: 100));
    await short.up();
    await tester.pump(const Duration(milliseconds: 600));
    expect(key.currentState!.isOpen, isFalse);
    final touch = await tester.startGesture(const Offset(70, 50));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isTrue);
    expect(tester.getTopLeft(find.byKey(panel)), const Offset(70, 50));
    await touch.up();
    key.currentState!.close();
    await tester.pump();
    final mouse = await tester.startGesture(const Offset(40, 30), kind: PointerDeviceKind.mouse);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isFalse);
    await mouse.up();
  });

  testWidgets('空 triggers 不自动打开，toggle 与 Esc 可以开闭', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(host(key: key));
    await tester.tapAt(const Offset(40, 30));
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.toggle(position: const Offset(300, 200));
    await tester.pump();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    expect(find.byKey(panel), findsNothing);
    key.currentState!.toggle(position: const Offset(300, 200));
    await tester.pump();
    key.currentState!.toggle(position: const Offset(500, 200));
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('触发区域移动后菜单仍停在原坐标，不匹配目标宽度', (tester) async {
    final key = GlobalKey<ElPopupState>();
    var shift = 0.0;
    late StateSetter update;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(pageBuilder: (context, _, _) => builder(context)),
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return ElView(
              style: ElStyle(alignment: Alignment.topLeft),
              child: ElView(
                style: ElStyle(padding: EdgeInsets.only(left: shift)),
                child: ElPopup.pointer(
                  key: key,
                  triggers: const {},
                  builder: (_) => const ElView(key: panel, style: ElStyle(width: 120, height: 80)),
                  child: const ElView(style: ElStyle(width: 400, height: 100)),
                ),
              ),
            );
          },
        ),
      ),
    );
    key.currentState!.open(position: const Offset(300, 200));
    await tester.pump();
    update(() => shift = 150);
    await tester.pump();
    expect(tester.getRect(find.byKey(panel)), const Rect.fromLTWH(300, 200, 120, 80));
  });

  testWidgets('唯一活动菜单，卸载旧菜单不破坏新菜单的全局关闭', (tester) async {
    final first = GlobalKey<ElPopupState>();
    final second = GlobalKey<ElPopupState>();
    var showFirst = true;
    late StateSetter update;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(pageBuilder: (context, _, _) => builder(context)),
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Column(
              children: [
                if (showFirst)
                  ElPopup.pointer(
                    key: first,
                    builder: (_) => const ElView(style: ElStyle(width: 120, height: 80)),
                    child: const ElView(style: ElStyle(width: 100, height: 50)),
                  ),
                ElPopup.pointer(
                  key: second,
                  builder: (_) => const ElView(key: panel, style: ElStyle(width: 120, height: 80)),
                  child: const ElView(style: ElStyle(width: 100, height: 50)),
                ),
              ],
            );
          },
        ),
      ),
    );
    first.currentState!.open(position: const Offset(300, 200));
    await tester.pump();
    second.currentState!.open(position: const Offset(500, 200));
    await tester.pump();
    expect(first.currentState!.isOpen, isFalse);
    expect(second.currentState!.isOpen, isTrue);
    update(() => showFirst = false);
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(700, 500));
    expect(second.currentState!.isOpen, isFalse);
    await gesture.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('退场中重开更新坐标并恢复交互，卸载取消所有计时器', (tester) async {
    final key = GlobalKey<ElPopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        transition: const .slide(duration: Duration(milliseconds: 100)),
        triggers: {ElPopupTrigger.hover},
      ),
    );
    key.currentState!.open(position: const Offset(300, 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    key.currentState!.close();
    await tester.pump(const Duration(milliseconds: 30));
    key.currentState!.open(position: const Offset(500, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    expect(key.currentState!.isOpen, isTrue);
    expect(tester.getTopLeft(find.byKey(panel)), const Offset(500, 300));
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(panel), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
