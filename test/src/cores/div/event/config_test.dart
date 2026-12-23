import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ElEvent.defaultConfig = const ElEventConfig());

  testWidgets('长按按设备筛选，未匹配时保留同一节点的点击', (tester) async {
    final calls = <String>[];
    Future<void> hold(PointerDeviceKind kind, {Set<PointerDeviceKind>? devices}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ElView(
            event: ElEvent(
              config: ElEventConfig(longPressDevices: devices),
              onLongPress: (_) => calls.add('longPress'),
              onTap: (_) => calls.add('tap'),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(40, 40), kind: kind);
      await tester.pump(kLongPressTimeout);
      await gesture.up();
      await gesture.removePointer();
    }

    await hold(.mouse);
    expect(calls, ['longPress'], reason: '默认保留鼠标长按');
    ElEvent.defaultConfig = const ElEventConfig(longPressDevices: {.touch});
    await hold(.mouse);
    await hold(.touch);
    await hold(.mouse, devices: {.mouse});
    await hold(.touch, devices: {});
    expect(calls, ['longPress', 'tap', 'longPress', 'longPress', 'tap']);
  });

  testWidgets('不匹配设备的内层长按不影响外层长按的等待时间', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          event: ElEvent(
            config: const ElEventConfig(longPressDelay: Duration(milliseconds: 100)),
            onLongPress: (_) => calls.add('parent'),
          ),
          child: ElView(
            event: ElEvent(
              config: const ElEventConfig(longPressDevices: {.touch}, longPressDelay: Duration.zero),
              onLongPress: (_) => calls.add('child'),
              onTap: (_) => calls.add('tap'),
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.startGesture(const Offset(40, 40), kind: .mouse);
    await tester.pump(const Duration(milliseconds: 99));
    expect(calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await mouse.up();
    expect(calls, ['parent']);
  });

  testWidgets('移动取消较早的长按后，余下候选仍按最初按下时间识别，相同延迟一起冒泡', (tester) async {
    final calls = <String>[];
    const outer = ElEventConfig(longPressDelay: Duration(milliseconds: 150));
    ElEvent.defaultConfig = const ElEventConfig(longPressCancelDistance: 3);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          event: ElEvent(config: outer.copyWith(longPressCancelDistance: 10), onLongPress: (_) => calls.add('outer')),
          child: ElView(
            event: ElEvent(
              config: outer.copyWith(longPressCancelDistance: 10),
              onLongPress: (_) => calls.add('middle'),
            ),
            child: ElView(
              event: ElEvent(
                config: const ElEventConfig(longPressDelay: Duration(milliseconds: 50)),
                onLongPress: (_) => calls.add('inner'),
              ),
            ),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(40, 40));
    await finger.moveBy(const Offset(5, 0));
    await tester.pump(const Duration(milliseconds: 149));
    expect(calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await finger.up();
    expect(calls, ['middle', 'outer']);
  });

  testWidgets('局部非 null 配置覆盖全局，未设置的配置逐字段回退', (tester) async {
    ElEvent.defaultConfig = const ElEventConfig(
      doubleTapInterval: Duration(milliseconds: 80),
      dragDevices: {PointerDeviceKind.mouse},
    );
    var doubles = 0;
    var drags = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          style: const ElStyle(width: 200, height: 200),
          event: ElEvent(
            config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 200)),
            onDoubleTap: (_) => doubles++,
            onDragStart: (_) => drags++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(ElView));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byType(ElView));
    expect(doubles, 1);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(ElView)));
    await gesture.moveBy(const Offset(60, 0));
    await gesture.up();
    expect(drags, 0, reason: '局部没有 dragDevices，应继承全局的鼠标白名单');
  });

  testWidgets('注册双击后默认延迟单击直到判定窗口结束', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          style: const ElStyle(width: 200, height: 200),
          event: ElEvent(
            config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 40)),
            onTap: (_) => taps++,
            onDoubleTap: (_) {},
          ),
        ),
      ),
    );
    try {
      await tester.tap(find.byType(ElView));
      expect(taps, 0);
      await tester.pump(const Duration(milliseconds: 39));
      expect(taps, 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(taps, 1);
    } finally {
      // 断言失败时也清空连击窗口，避免遗留计时器干扰测试结果。
      await tester.pump(const Duration(milliseconds: 40));
    }
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('注册双击后默认抑制双击过程中的单击', (tester) async {
    var taps = 0;
    var doubles = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          style: const ElStyle(width: 200, height: 200),
          event: ElEvent(
            config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 40)),
            onTap: (_) => taps++,
            onDoubleTap: (_) => doubles++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(ElView));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byType(ElView));
    await tester.pumpAndSettle();
    expect((taps, doubles), (0, 1));
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('ignoreDoubleTapDelay 全局配置在调用时读取', (tester) async {
    var taps = 0;
    final event = ElEvent(
      config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 40)),
      onTap: (_) => taps++,
      onDoubleTap: (_) {},
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(style: const ElStyle(width: 200, height: 200), event: event),
      ),
    );
    ElEvent.defaultConfig = const ElEventConfig(ignoreDoubleTapDelay: true);
    await tester.tap(find.byType(ElView));
    expect(taps, 1);
    await tester.pump(const Duration(milliseconds: 40));
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('默认单击等待双击判定，双击只派发一次双击事件', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          style: const ElStyle(width: 80, height: 80),
          event: ElEvent(onTap: (_) => events.add('tap'), onDoubleTap: (_) => events.add('double')),
        ),
      ),
    );
    final target = find.byType(ElView);
    await tester.tap(target);
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 350));
    expect(events, ['tap']);
    events.clear();
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 350));
    expect(events, ['double']);
  }, timeout: const Timeout(Duration(seconds: 1)));

  testWidgets('已有 ElEvent 在读取时使用最新 defaultConfig，显式 false 不回退', (tester) async {
    var taps = 0;
    final event = ElEvent(
      config: const ElEventConfig(ignoreDoubleTapDelay: false),
      onTap: (_) => taps++,
      onDoubleTap: (_) {},
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(style: const ElStyle(width: 200, height: 200), event: event),
      ),
    );
    ElEvent.defaultConfig = const ElEventConfig(ignoreDoubleTapDelay: true, dragDevices: {});
    await tester.tap(find.byType(ElView));
    expect(taps, 0);
    await tester.pump(const Duration(milliseconds: 350));
    expect(taps, 1);
  });
}
