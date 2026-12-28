import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/drag_pointer_lock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const visible = Scrollbar(alwaysVisible: true);
  final bars = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);
  ScrollbarPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(bars).foregroundPainter! as ScrollbarPainter;

  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    double height = 200,
    TextDirection textDirection = .ltr,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: textDirection,
        child: Center(
          child: SizedBox(width: 240, height: height, child: child),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('普通绑定拖动滑块，取消或程序接管都在原地恢复正文光标', (tester) async {
    final driver = ScrollDriver();
    addTearDown(driver.dispose);
    var enters = 0;
    await mount(
      tester,
      Scroll.single(
        controller: driver,
        scrollbar: visible,
        child: SizedBox(
          height: 1000,
          child: Div(
            event: .new(cursor: SystemMouseCursors.text, onPointerEnter: (_) => enters++),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final thumb = tester.getTopRight(bars) + const Offset(-3, 10);
    await mouse.addPointer(location: thumb);
    for (final cancel in [false, true]) {
      await mouse.moveTo(thumb);
      await mouse.down(thumb);
      final before = enters;
      await mouse.moveTo(tester.getCenter(bars));
      await tester.pump();
      expect(enters, before);
      expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
      if (cancel) {
        await mouse.cancel();
      } else {
        driver.jumpTo(0);
      }
      await tester.pump();
      expect(enters, before + 1);
      expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.text);
      if (!cancel) await mouse.up();
    }
  });

  testWidgets('触屏长按滑块不锁鼠标，鼠标按轨道跳转后设备移除也要结束拖动', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await mount(tester, Scroll.single(controller: controller, scrollbar: visible, child: const SizedBox(height: 1000)));
    final touch = await tester.startGesture(tester.getTopRight(bars) + const Offset(-3, 10));
    expect(controller.position.motion, ScrollMotion.idle);
    await tester.pump(kLongPressTimeout);
    expect(controller.position.motion, ScrollMotion.thumb);
    expect(DragPointerLock.isActive, isFalse);
    await touch.up();
    final track = tester.getRect(bars).centerRight - const Offset(3, 0);
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: track);
    await mouse.down(track);
    expect(DragPointerLock.isActive, isTrue);
    await mouse.removePointer();
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse);
    expect(controller.position.motion, ScrollMotion.idle);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('触控笔长按才抓取滑块，取消或禁用后不再启动，重新按下仍可拖动', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    Future<void> show(bool interactive) => mount(
      tester,
      Scroll.single(
        controller: controller,
        scrollbar: DesktopScrollbar(alwaysVisible: true, interactive: interactive),
        child: const SizedBox(height: 1000),
      ),
    );
    await show(true);
    final thumb = tester.getTopRight(bars) + const Offset(-5, 12);
    final canceled = await tester.startGesture(thumb, kind: .stylus);
    expect(controller.position.motion, ScrollMotion.idle);
    await canceled.cancel();
    await tester.pump(kLongPressTimeout);
    expect(controller.position.motion, ScrollMotion.idle);
    final disabled = await tester.startGesture(thumb, kind: .stylus);
    await show(false);
    await show(true);
    await tester.pump(kLongPressTimeout);
    expect(controller.position.motion, ScrollMotion.idle);
    await disabled.up();
    final pen = await tester.startGesture(thumb, kind: .stylus);
    await tester.pump(kLongPressTimeout);
    expect(controller.position.motion, ScrollMotion.thumb);
    expect(DragPointerLock.isActive, isFalse);
    await pen.moveBy(const .new(0, 30));
    expect(controller.offset, greaterThan(0));
    await pen.cancel();
    expect(controller.position.motion, ScrollMotion.idle);
  }, variant: TargetPlatformVariant.only(.windows));

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('触摸仅长按滑块启动拖动，系统反馈一次；同一滚动条外接鼠标立即定位', (tester) async {
      final feedback = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate' || call.method == 'SystemSound.play') feedback.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final controller = ScrollDriver();
      addTearDown(controller.dispose);
      await mount(
        tester,
        Scroll.single(
          controller: controller,
          scrollbar: platform == .iOS
              ? const IosScrollbar(alwaysVisible: true)
              : const AndroidScrollbar(alwaysVisible: true),
          child: const SizedBox(height: 1000),
        ),
      );
      final edge = tester.getTopRight(bars);
      final thumb = edge + const Offset(-2, 12);
      final track = edge + const Offset(-2, 100);
      await tester.tapAt(track);
      await tester.tapAt(thumb);
      final blank = await tester.startGesture(track);
      await tester.pump(kLongPressTimeout);
      expect(controller.position.motion, ScrollMotion.idle);
      await blank.up();
      final early = await tester.startGesture(thumb);
      await early.moveBy(const .new(0, 40));
      await tester.pump(kLongPressTimeout);
      await early.up();
      expect(controller.offset, 0);
      expect(feedback, isEmpty);

      final finger = await tester.startGesture(thumb);
      await tester.pump(kLongPressTimeout - const Duration(milliseconds: 1));
      expect(controller.position.motion, ScrollMotion.idle);
      expect(feedback, isEmpty);
      await tester.pump(const .new(milliseconds: 1));
      expect(controller.position.motion, ScrollMotion.thumb);
      expect(controller.offset, 0);
      expect(DragPointerLock.isActive, isFalse);
      if (platform == .iOS) expect(painter(tester).thickness, 8);
      await finger.moveBy(const .new(0, 50));
      expect(controller.offset, greaterThan(0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(controller.position.motion, ScrollMotion.idle);
      expect(feedback, [if (platform == .iOS) 'SystemSound.play', 'HapticFeedback.vibrate']);
      feedback.clear();
      controller.jumpTo(0);
      await tester.pump();
      final mouse = await tester.startGesture(track, kind: .mouse);
      expect(controller.offset, closeTo(400, .01));
      expect(DragPointerLock.isActive, isTrue);
      await mouse.up();
      expect(feedback, isEmpty);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('原地切换滑块形状和默认圆角不影响命中、位置和拖动', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    Future<void> show(Scrollbar config) =>
        mount(tester, Scroll.single(controller: controller, scrollbar: config, child: const SizedBox(height: 1200)));
    await show(visible);
    final bar = painter(tester);
    final corner = tester.getTopRight(bars);
    final mouse = await tester.startGesture(corner + const Offset(-3, 6), kind: .mouse);
    await mouse.moveBy(const .new(0, 35));
    await tester.pump();
    final before = controller.offset;
    expect(before, greaterThan(0));
    const shape = StadiumBorder();
    await show(const .new(alwaysVisible: true, thumbShape: shape));
    expect(painter(tester), same(bar));
    expect(bar.radius, isNull);
    expect(bar.shape, shape);
    expect(controller.offset, before);
    await mouse.moveBy(const .new(0, 30));
    await tester.pump();
    expect(controller.offset, greaterThan(before));
    await mouse.up();
    await show(visible);
    expect(bar.shape, isNull);
    expect(bar.radius, const Radius.circular(4));
  });

  testWidgets('基础滚动条的常态、悬停和拖动配色跟随子树明暗主题', (tester) async {
    final list = Scroll.single(scrollbar: visible, child: const SizedBox(height: 1000));
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    for (final (brightness, normal, hover, drag) in const <(Brightness, int, int, int)>[
      (.light, 0x66000000, 0x8a000000, 0xb3000000),
      (.dark, 0x80ffffff, 0xa8ffffff, 0xd1ffffff),
    ]) {
      await mount(
        tester,
        ThemeModeProvider(
          data: .new(brightness: brightness),
          child: list,
        ),
      );
      final bar = painter(tester);
      expect(bar.color, Color(normal));
      final thumb = tester.getTopRight(bars) + const Offset(-3, 10);
      await mouse.moveTo(thumb);
      await tester.pump();
      expect(bar.color, Color(hover));
      await mouse.down(thumb);
      await tester.pump();
      expect(bar.color, Color(drag));
      await mouse.up();
      await tester.pump(); // 拖动解锁后，帧尾恢复指针所在位置的悬停。
      expect(bar.color, Color(hover));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(bar.color, Color(normal));
    }
  });

  testWidgets('可选的轨道悬停色与滑块悬停色相互独立，离开回到常态', (tester) async {
    const bar = Scrollbar(
      alwaysVisible: true,
      thumbColor: .new(0xffcdcdcd),
      trackHoverThumbColor: .new(0xffc0c0c0),
      hoverColor: .new(0xffa6a6a6),
    );
    await mount(tester, Scroll.single(scrollbar: bar, child: const SizedBox(height: 2000)));
    final slider = painter(tester);
    final edge = tester.getTopRight(bars);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(bars));
    for (final (dx, dy, color) in [
      (-3.0, 115.0, bar.trackHoverThumbColor),
      (-3.0, 10.0, bar.hoverColor),
      (-100.0, 8.0, bar.thumbColor),
    ]) {
      await mouse.moveTo(edge + Offset(dx, dy));
      await tester.pump();
      expect(slider.color, color);
    }
  });

  testWidgets('横移至最右侧后双轴内容收窄，轨道同步失效且偏移回正', (tester) async {
    final x = ScrollDriver();
    addTearDown(x.dispose);
    final widths = <double>[];
    final width = ValueNotifier(900.0);
    addTearDown(width.dispose);
    final view = ScrollObserver(
      onDimensions: (p) {
        if (p.axis == .horizontal) widths.add(p.maxScrollExtent);
      },
      child: TwoAxisScroll.virtual(
        physics: .clamp,
        horizontalController: x,
        scrollbar: visible,
        widthListenable: width,
        contentWidth: (_) => width.value,
        segments: const [SizedBox(child: SizedBox(height: 32))],
      ),
    );
    await mount(tester, view);
    x.jumpTo(x.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(widths.last, 660);
    widths.clear();
    width.value = 210;
    await tester.pumpAndSettle();
    expect(x.offset, 0);
    expect(widths, contains(0.0));
  });

  test('iOS 拖动时加宽，但不会小于自定义的常态厚度', () {
    expect(const IosScrollbar().activeThickness, 8);
    expect(const IosScrollbar(thickness: 10).activeThickness, 10);
  });

  testWidgets('桌面轨道唤出固定宽度的滑块，滑块两侧留白也能原位抓取', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await mount(tester, Scroll.single(controller: controller, child: const SizedBox(height: 3000)));
    final bar = painter(tester);
    final edge = tester.getTopRight(bars);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(bars));
    await mouse.moveTo(edge + const Offset(-5, 100));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    expect(bar.fadeoutOpacityAnimation.value, closeTo(Curves.fastOutSlowIn.transform(1 / 3), .001));
    await tester.pumpAndSettle();
    expect((bar.thickness, bar.crossAxisMargin, bar.minLength), (6, 2, 36));
    expect(bar.color, const Color(0x72000000));
    expect(bar.hitTestOnlyThumbInteractive(const .new(229, 10), .mouse), isFalse);
    expect(bar.hitTestOnlyThumbInteractive(const .new(231, 10), .mouse), isTrue);
    expect(bar.hitTestOnlyThumbInteractive(const .new(239, 10), .mouse), isTrue);
    final grab = edge + const Offset(-1, 30);
    await mouse.moveTo(grab);
    await tester.pump();
    expect((bar.thickness, bar.color), (6, const Color(0x99000000)));
    await mouse.down(grab);
    expect(controller.offset, 0, reason: '按住滑块右侧留白不应当做轨道跳转');
    await mouse.moveBy(const .new(0, 41));
    await tester.pump();
    expect(controller.offset, closeTo(700, .01));
    await mouse.up();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.desktop());

  for (final bar in const <Scrollbar>[
    visible,
    DesktopScrollbar(alwaysVisible: true),
    IosScrollbar(alwaysVisible: true),
    AndroidScrollbar(alwaysVisible: true),
  ]) {
    testWidgets('${bar.runtimeType} 鼠标按下轨道立即定位到滑块中心，保持按下可继续拖动', (tester) async {
      final controller = ScrollDriver();
      addTearDown(controller.dispose);
      await mount(tester, Scroll.single(controller: controller, scrollbar: bar, child: const SizedBox(height: 3000)));
      final center = tester.getRect(bars).centerRight - Offset(bar.crossAxisMargin + bar.thickness / 2, 0);
      final drag = await tester.startGesture(center, kind: .mouse);
      expect(controller.offset, closeTo(1400, .01), reason: '按下时已定位，不等抬起或动画');
      expect(controller.position.motion, ScrollMotion.thumb);
      expect(DragPointerLock.isActive, isTrue);
      await drag.moveBy(const .new(0, 120));
      expect(controller.offset, 2800);
      await drag.up();
      expect(DragPointerLock.isActive, isFalse);
      await tester.pumpAndSettle();
      expect(controller.offset, 2800);
    });
  }

  testWidgets('不注入 Provider 也按当前列表的平台安装滚动条', (tester) async {
    for (final platform in TargetPlatform.values) {
      await mount(
        tester,
        Scroll.single(
          scrollBehavior: const ScrollBehavior().copyWith(platform: platform),
          child: const SizedBox(height: 1000),
        ),
      );
      final expected = switch (platform) {
        .android || .fuchsia => const AndroidScrollbar(),
        .iOS => const IosScrollbar(),
        .windows || .macOS || .linux => const DesktopScrollbar(),
      };
      expect(painter(tester).thickness, expected.thickness, reason: platform.name);
      expect(painter(tester).ignorePointer, !expected.interactive, reason: platform.name);
    }
  });

  testWidgets('按住时使用同一个活动，拖至两端和取消都不触发越界刷新', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    var starts = 0, ends = 0, refreshes = 0;
    await mount(
      tester,
      Scroll.single(
        controller: controller,
        physics: .bounce,
        scrollbar: visible,
        onRefresh: () async {
          refreshes++;
        },
        child: const SizedBox(height: 1000),
      ),
    );
    final activity = controller.position.isScrollingNotifier;
    activity.addListener(() {
      if (activity.value) {
        starts++;
      } else {
        ends++;
      }
    });
    expect(controller.positions, hasLength(1));
    final origin = tester.getTopRight(bars) + const Offset(-3, 10);
    final mouse = await tester.startGesture(origin, kind: .mouse);
    await mouse.moveBy(const .new(0, 80));
    await tester.pump();
    expect(controller.offset, closeTo(400, .01));
    await mouse.moveTo(origin + const Offset(50, 350));
    await tester.pump();
    expect(controller.offset, 800);
    await mouse.moveTo(origin - const Offset(0, 240));
    await tester.pump();
    expect(controller.offset, 0);
    expect(controller.position.isScrollingNotifier.value, isTrue);
    await mouse.cancel();
    await tester.pumpAndSettle();
    expect(controller.position.isScrollingNotifier.value, isFalse);
    expect((starts, ends, refreshes), (1, 1, 0));
  });

  for (final reverse in [false, true]) {
    testWidgets('RTL 横向滚动，反向=$reverse，点击定位后继续拖动', (tester) async {
      final controller = ScrollDriver();
      addTearDown(controller.dispose);
      await mount(
        tester,
        Scroll(
          controller: controller,
          scrollDirection: .horizontal,
          reverse: reverse,
          scrollbar: visible,
          children: const [SizedBox(width: 1200)],
        ),
        textDirection: .rtl,
      );
      final center = tester.getRect(bars).bottomCenter - const Offset(0, 3);
      final mouse = await tester.startGesture(center, kind: .mouse);
      await tester.pump();
      expect(controller.offset, closeTo(480, .01));
      await mouse.moveBy(const .new(48, 0));
      await tester.pump();
      expect(controller.offset, closeTo(reverse ? 720 : 240, .01));
      await mouse.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('双轴条带分别拖动，不修改另一轴；位置被程序接管后不再跟手', (tester) async {
    final x = ScrollDriver(), y = ScrollDriver();
    addTearDown(x.dispose);
    addTearDown(y.dispose);
    await mount(
      tester,
      TwoAxisScroll.virtual(
        horizontalController: x,
        verticalController: y,
        contentWidth: (_) => 1200,
        scrollbar: visible,
        segments: const [SizedBox(child: SizedBox(height: 1000))],
      ),
    );
    expect(bars, findsNWidgets(2));
    final bounds = tester.getRect(bars.first);
    final horizontal = await tester.startGesture(bounds.bottomLeft + const Offset(10, -3), kind: .mouse);
    await horizontal.moveBy(const .new(80, 0));
    await tester.pump();
    expect(x.offset, closeTo(400, .01));
    expect(y.offset, 0);
    await horizontal.up();
    final vertical = await tester.startGesture(bounds.topRight + const Offset(-3, 10), kind: .mouse);
    await vertical.moveBy(const .new(0, 80));
    await tester.pump();
    expect(y.offset, closeTo(400, .01));
    expect(x.offset, closeTo(400, .01));
    y.jumpTo(100);
    await vertical.moveBy(const .new(0, 40));
    await vertical.up();
    await tester.pumpAndSettle();
    expect(y.offset, 100);
  });

  testWidgets('短视口可拖到底；尺寸变化后没有溢出不占命中，恢复时重新绘制', (tester) async {
    final scroll = ScrollDriver();
    addTearDown(scroll.dispose);
    Future<void> show(double height, double content) => mount(
      tester,
      Scroll(
        controller: scroll,
        scrollbar: visible,
        children: [SizedBox(height: content)],
      ),
      height: height,
    );
    await show(12, 1000);
    final start = tester.getTopRight(bars) + const Offset(-3, 4);
    final drag = await tester.startGesture(start, kind: .mouse);
    await drag.moveBy(const .new(0, 12));
    await drag.up();
    await tester.pumpAndSettle();
    expect(scroll.offset, 988);
    scroll.jumpTo(0);
    await show(200, 80);
    expect(painter(tester).hitTest(const .new(237, 10)), isFalse);
    await show(200, 1000);
    expect(painter(tester).hitTestOnlyThumbInteractive(const .new(237, 10), .mouse), isTrue);
    await show(200, 80);
    await show(200, 1000);
    expect(painter(tester).hitTestOnlyThumbInteractive(const .new(237, 10), .mouse), isTrue);
  });

  testWidgets('可单独关闭默认滚动条；禁用交互时滑块和轨道均不吞掉正文点击', (tester) async {
    var clicks = 0;
    Future<void> show(Scrollbar? bar) => mount(
      tester,
      Scroll(
        scrollbar: bar,
        children: [
          Div(
            style: const .new(height: 1000),
            event: .new(onTap: (_) => clicks++),
          ),
        ],
      ),
    );
    await show(null);
    expect(bars, findsOneWidget);
    await show(const NoScrollbar());
    expect(bars, findsNothing);
    expect(DragPointerLock.isActive, isFalse);
    await show(const .new(alwaysVisible: true, interactive: false));
    final thumb = tester.getTopRight(bars) + const Offset(-3, 10);
    await tester.tapAt(thumb, kind: .mouse);
    await tester.pump();
    expect(clicks, 1);
    await tester.tapAt(thumb + const Offset(0, 100), kind: .mouse);
    await tester.pump();
    expect(clicks, 2);
    await show(visible);
    await tester.tapAt(thumb + const Offset(0, 100), kind: .mouse);
    await tester.pump();
    expect(clicks, 2);
  });

  testWidgets('内层滚动不唤醒外层，两份相同配置不共享动画和拖动', (tester) async {
    final inner = ScrollDriver();
    addTearDown(inner.dispose);
    const bar = Scrollbar();
    await mount(
      tester,
      Scroll(
        scrollbar: bar,
        children: [
          SizedBox(
            height: 150,
            child: Scroll(controller: inner, scrollbar: bar, children: const [SizedBox(height: 1200)]),
          ),
          const SizedBox(height: 1000),
        ],
      ),
    );
    inner.jumpTo(65);
    await tester.pumpAndSettle();
    Iterable<double> opacities() => tester
        .widgetList<CustomPaint>(bars)
        .map((w) => (w.foregroundPainter! as ScrollbarPainter).fadeoutOpacityAnimation.value);
    expect(opacities(), [0, 1]);
    await tester.pump(const .new(milliseconds: 601));
    await tester.pumpAndSettle();
    expect(opacities(), [0, 0]);
  });

  testWidgets('悬停唤出并加宽，按住时离开不隐藏，松开后淡出，滚轮仍走宿主位置', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await mount(
      tester,
      Scroll(
        controller: controller,
        scrollbar: const .new(
          thickness: 4,
          activeThickness: 8,
          thumbColor: .new(0xff111111),
          hoverColor: .new(0xff222222),
          dragColor: .new(0xff333333),
          fadeDelay: .new(milliseconds: 300),
        ),
        children: const [SizedBox(height: 1000)],
      ),
    );
    final bar = painter(tester);
    expect(bar.fadeoutOpacityAnimation.value, 0);
    final thumb = tester.getTopRight(bars) + const Offset(-2, 10);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: .zero);
    await mouse.moveTo(thumb);
    await tester.pumpAndSettle();
    expect(bar.fadeoutOpacityAnimation.value, 1);
    expect(bar.thickness, 8);
    expect(bar.color, const Color(0xff222222));
    await mouse.down(thumb);
    await mouse.moveTo(thumb + const Offset(80, 5));
    await tester.pump(const .new(seconds: 1));
    expect(bar.color, const Color(0xff333333));
    expect(bar.fadeoutOpacityAnimation.value, 1);
    await mouse.up();
    await tester.pump(const .new(milliseconds: 301));
    await tester.pumpAndSettle();
    expect(bar.fadeoutOpacityAnimation.value, 0);
    expect(bar.thickness, 4);
    await mouse.moveTo(thumb);
    await tester.pumpAndSettle();
    final before = controller.offset;
    await tester.sendEventToBinding(PointerScrollEvent(position: thumb, scrollDelta: const .new(0, 40)));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(before));
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('拖动中移除条带，保留视口，旧指针不能继续改动滚动位置', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    Future<void> show(Scrollbar config) => mount(
      tester,
      Scroll.virtual(
        controller: controller,
        scrollbar: config,
        segments: const [SizedBox(child: SizedBox(height: 1000))],
      ),
    );
    await show(visible);
    final drag = await tester.startGesture(tester.getTopRight(bars) + const Offset(-3, 10), kind: .mouse);
    await drag.moveBy(const .new(0, 80));
    await tester.pump();
    expect(controller.offset, closeTo(400, .01));
    await show(const NoScrollbar());
    expect(bars, findsNothing);
    expect(controller.position.isScrollingNotifier.value, isFalse);
    await drag.moveBy(const .new(0, 80));
    await drag.up();
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(400, .01));
    await show(visible);
    expect(painter(tester).hitTestOnlyThumbInteractive(const .new(237, 90), .mouse), isTrue);
  });
}
