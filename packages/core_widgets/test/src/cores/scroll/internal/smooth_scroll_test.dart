import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewport.dart' show ScrollViewport, VirtualViewport;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart' show MouseRegion;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

Widget _app(GlobalKey<ScrollState> controller, {double initialPixels = 0}) => Directionality(
  textDirection: .ltr,
  child: ScrollConfiguration(
    behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
    child: Div(
      style: .new(alignment: .center),
      child: SizedBox(
        width: 300,
        height: 400,
        child: KeyedSubtree(
          key: ValueKey('smooth-scroll'),
          child: Scroll(
            initialPixels: initialPixels,
            key: controller,
            scrollbar: const NoScrollbar(),
            physics: .clamp,
            children: [SizedBox(child: Div(style: .new(height: 1800)))],
          ),
        ),
      ),
    ),
  ),
);

Future<void> _wheel(WidgetTester tester, double delta, {int ms = 0}) => tester.sendEventToBinding(
  PointerScrollEvent(
    position: tester.getCenter(find.byKey(ValueKey('smooth-scroll'))),
    scrollDelta: .new(0, delta),
    timeStamp: .new(milliseconds: ms),
  ),
);

void main() {
  final windows = TargetPlatformVariant.only(.windows);
  testWidgets('嵌套的官方子列表使用自己的 SDK 位置，内外层独立移动', (tester) async {
    final outer = GlobalKey<ScrollState>();
    final inner = ScrollController();
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          style: .new(height: 400),
          child: Scroll(
            key: outer,
            children: [
              Div(
                style: .new(height: 240),
                child: Scrollable(
                  controller: inner,
                  viewportBuilder: (_, offset) => Viewport(
                    offset: offset,
                    slivers: [
                      MountedSliver(
                        itemCount: 50,
                        itemBuilder: (context, index) => Div(style: .new(height: 36), child: Text('Row $index')),
                      ),
                    ],
                  ),
                ),
              ),
              Div(style: .new(height: 500)),
            ],
          ),
        ),
      ),
    );
    final sdk = Scrollable.of(tester.element(find.byType(Viewport)));
    final host = tester.renderObject<ScrollViewport>(find.byType(VirtualViewport));
    expect(inner.position, same(sdk.position));
    expect(host.state, same(outer.currentState));
    inner.jumpTo(60);
    await tester.pump();
    expect(sdk.position.pixels, 60);
    expect(host.state.offset, 0);
    host.state.jumpTo(40);
    await tester.pump();
    expect(host.state.offset, 40);
    expect(inner.offset, 60);
  });

  testWidgets('Windows 默认滚轮在真实位置上逐帧变化并累积连滚目标', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(_app(controller, initialPixels: 140));
    expect(tester.renderObject<ScrollViewport>(find.byType(VirtualViewport)).state, same(controller.currentState));
    expect(controller.currentState!.offset, closeTo(140, 0.01));

    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(.new(milliseconds: 16));
    expect(controller.currentState!.offset, inExclusiveRange(140, 260));

    await _wheel(tester, 120, ms: 50);
    await tester.pumpAndSettle();
    expect(controller.currentState!.offset, closeTo(440, 0.01));
  }, variant: windows);

  testWidgets('滚轮到位后不再逐帧等待，续滚仍属于同一次活动', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(_app(controller));
    final activity = controller.currentState!.isScrolling;
    final changes = <bool>[];
    activity.addListener(() => changes.add(activity.value));

    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    expect(controller.currentState!.offset, 120);
    expect(tester.binding.transientCallbackCount, 0);
    expect(changes, [true]);

    await tester.pump(const .new(milliseconds: 100));
    await _wheel(tester, 120, ms: 300);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 75));
    expect(controller.currentState!.offset, inExclusiveRange(120, 240));
    expect(changes, [true]);
    await tester.pump(const .new(milliseconds: 150));
    expect(controller.currentState!.offset, 240);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pump(const .new(milliseconds: 124));
    expect(changes, [true]);
    await tester.pump(const .new(milliseconds: 1));
    expect(changes, [true, false]);
  }, variant: windows);

  testWidgets('平滑滚轮沿用当前系统光标，停稳或主动移鼠才切换到落点', (tester) async {
    final controller = GlobalKey<ScrollState>();
    // 直接记录平台换形命令，不能只看 Flutter 内部是否进入 uncontrolled 状态。
    final commands = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.mouseCursor, (call) async {
      if (call.method == 'activateSystemCursor') commands.add(call.arguments['kind'] as String);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.mouseCursor, null));
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: KeyedSubtree(
          key: const ValueKey('smooth-scroll'),
          child: Scroll(
            key: controller,
            scrollbar: const NoScrollbar(),
            children: const [
              MouseRegion(cursor: SystemMouseCursors.text, child: SizedBox(height: 360)),
              MouseRegion(cursor: SystemMouseCursors.click, child: SizedBox(height: 800)),
            ],
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.byType(Scroll)));
    await tester.pump();
    expect(commands, ['text']);

    for (final ms in [0, 300]) {
      await _wheel(tester, 120, ms: ms);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 200));
      await tester.pump(const .new(milliseconds: 100));
      expect(commands, ['text'], reason: '没有新光标候选不代表应回退到箭头');
    }
    await tester.pump(const .new(milliseconds: 50));
    expect(commands, ['text', 'click']);

    await _wheel(tester, -240, ms: 800);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 160));
    expect(commands, ['text', 'click']);
    await mouse.moveBy(const .new(1, 0));
    expect(commands, ['text', 'click', 'text']);
    await tester.pump(const .new(milliseconds: 250));
  }, variant: windows);

  testWidgets('静止鼠标下续滚不点亮中途行，停止或跳转后只恢复真实落点', (tester) async {
    final controller = GlobalKey<ScrollState>();
    final entries = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: KeyedSubtree(
          key: const ValueKey('smooth-scroll'),
          child: Scroll(
            key: controller,
            scrollbar: const NoScrollbar(),
            children: [
              VirtualList.builder(
                itemCount: 100,
                itemExtent: 40,
                itemBuilder: (_, i) => Div(
                  style: const .new(onHover: .new(bgColor: .new(0xffe5f3ff))),
                  event: .new(onPointerEnter: (_) => entries.add(i)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse);
    final point = tester.getCenter(find.byType(Scroll));
    await mouse.addPointer(location: point);
    await tester.pump();
    final first = (point.dy / 40).floor();
    expect(entries, [first]);
    for (final ms in [0, 300]) {
      await _wheel(tester, 120, ms: ms);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 200));
      await tester.pump(const .new(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(entries, [first]);
    }
    await tester.pump(const .new(milliseconds: 50));
    expect(entries, [first, first + 6]);

    await _wheel(tester, 120, ms: 700);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 64));
    controller.currentState!.jumpTo(400);
    await tester.pump();
    expect(entries, [first, first + 6, first + 10]);
    await mouse.removePointer();
  }, variant: windows);

  testWidgets('续滚等待期间启动的定位动画不会被旧活动中断', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    final moving = controller.currentState!.animateTo(
      500,
      duration: const .new(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const .new(milliseconds: 175));
    expect(controller.currentState!.offset, inExclusiveRange(120, 500));
    await tester.pump(const .new(milliseconds: 125));
    await moving;
    expect(controller.currentState!.offset, 500);
  }, variant: windows);

  testWidgets('Android 的滚轮直接更新位置', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 120);
    await tester.pump();
    expect(controller.currentState!.offset, closeTo(120, 0.01));
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('滚轮动画进行中 jumpTo 接管活动，不允许旧目标回写', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 400);
    await tester.pump();
    await tester.pump(.new(milliseconds: 16));
    expect(controller.currentState!.offset, inExclusiveRange(0, 400));
    controller.currentState!.jumpTo(800);
    await tester.pumpAndSettle();
    expect(controller.currentState!.offset, closeTo(800, 0.01));
  }, variant: windows);
}
