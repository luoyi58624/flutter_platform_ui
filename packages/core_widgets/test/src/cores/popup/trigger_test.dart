import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  const target = Div(style: Style(width: 120, height: 40));
  const panel = Div(style: Style(width: 80, height: 30));
  const intent = HoverIntent(openDelay: Duration(milliseconds: 200), closeDelay: Duration(milliseconds: 80));

  Widget host({
    required GlobalKey<PopupState> key,
    Set<PopupTrigger> triggers = const {.hover},
    Set<PopupDismiss> dismissOn = const {},
    HoverIntent hoverIntent = intent,
    LongPressIntent longPressIntent = const LongPressIntent(),
    Widget child = target,
    bool Function(Offset?)? onOpening,
  }) => ElTestApp(
    home: Div(
      style: Style(alignment: Alignment.center),
      child: Popup(
        key: key,
        triggers: triggers,
        dismissOn: dismissOn,
        hoverIntent: hoverIntent,
        longPressIntent: longPressIntent,
        placement: .top,
        offset: const Offset(0, 24),
        onOpening: onOpening,
        builder: (_) => panel,
        child: child,
      ),
    ),
  );

  testWidgets('悬停按元素定位，跨过间隙移入面板保持打开，离开后延迟关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    final openings = <Offset?>[];
    await tester.pumpWidget(
      host(
        key: key,
        onOpening: (point) {
          openings.add(point);
          return true;
        },
      ),
    );
    final rect = tester.getRect(find.byWidget(target));
    final focus = FocusManager.instance.primaryFocus;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(rect.center);
    await tester.pump(const Duration(milliseconds: 199));
    expect(find.byWidget(panel), findsNothing);
    await mouse.moveTo(rect.topRight + const Offset(-5, 5));
    await tester.pump(const Duration(milliseconds: 1));
    final tip = tester.getRect(find.byWidget(panel));
    expect(tip.bottomCenter, rect.topCenter - const Offset(0, 24));
    expect(openings, [null]);
    await mouse.moveTo(rect.topCenter - const Offset(0, 4));
    await tester.pump(const Duration(milliseconds: 60));
    await mouse.moveTo(rect.topCenter - const Offset(0, 16));
    await tester.pump(const Duration(milliseconds: 60));
    expect(key.currentState!.isOpen, isTrue, reason: '安全区域包含目标与面板之间的间隙');
    await mouse.moveTo(tip.center);
    await tester.pump(const Duration(milliseconds: 300));
    expect(key.currentState!.isOpen, isTrue);
    expect(FocusManager.instance.primaryFocus, same(focus));
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 79));
    expect(key.currentState!.isOpen, isTrue);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byWidget(panel), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('鼠标拖出悬停面板不打断拖选，拖回保留，外部松手或取消才开始离开计时', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(host(key: key));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final cancel in [false, true]) {
      await mouse.moveTo(tester.getCenter(find.byWidget(target)));
      await tester.pump(intent.openDelay);
      final inside = tester.getCenter(find.byWidget(panel));
      await mouse.moveTo(inside);
      await mouse.down(inside);
      await mouse.moveTo(Offset.zero);
      await tester.tapAt(inside);
      await tester.pump(intent.closeDelay);
      expect(key.currentState!.isOpen, isTrue, reason: '另一指针松开不得结束鼠标拖选');
      await mouse.moveTo(inside);
      await mouse.up();
      await tester.pump(intent.closeDelay);
      expect(key.currentState!.isOpen, isTrue, reason: '返回面板后松开不应关闭');
      await mouse.down(inside);
      await mouse.moveTo(Offset.zero);
      if (cancel) {
        await mouse.cancel();
      } else {
        await mouse.up();
      }
      await tester.pump(const Duration(milliseconds: 79));
      expect(key.currentState!.isOpen, isTrue);
      await tester.pump(const Duration(milliseconds: 1));
      expect(key.currentState!.isOpen, isFalse);
    }
  });

  testWidgets('掠过、手动关闭、修改悬停配置、移除触发和卸载均取消待打开任务', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(host(key: key));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    final point = tester.getCenter(find.byWidget(target));
    for (final cancel in <Future<void> Function()>[
      () => mouse.moveTo(Offset.zero),
      () async => key.currentState!.close(),
      () => tester.pumpWidget(host(key: key, hoverIntent: const HoverIntent())),
      () => tester.pumpWidget(host(key: key, triggers: const {})),
      () => tester.pumpWidget(const Div(style: Style(width: 0, height: 0))),
    ]) {
      await mouse.moveTo(Offset.zero);
      await tester.pumpWidget(host(key: key));
      await mouse.moveTo(point);
      await tester.pump(const Duration(milliseconds: 50));
      await cancel();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byWidget(panel), findsNothing);
    }
    await mouse.removePointer();
  });

  testWidgets('点击触发器支持 Tab 聚焦和 Enter 激活，与长按配置共存', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(host(key: key, triggers: const {.click, .longPress}, dismissOn: const {.escape}));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(key.currentState!.isOpen, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(key.currentState!.isOpen, isTrue, reason: '带修饰键的 Escape 留给外层命令');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('Escape 尊重子控件否决，仅弹窗打开时阻止外层事件和 Flutter 默认操作', (tester) async {
    final key = GlobalKey<PopupState>();
    var veto = true;
    var outer = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          event: Event(onKeyDown: (_) => outer++),
          child: Popup(
            key: key,
            dismissOn: {.escape},
            builder: (_) => panel,
            child: Div(
              autofocus: true,
              event: Event(
                onKeyDown: (event) {
                  if (veto) event.preventDefault();
                },
              ),
              child: target,
            ),
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(key.currentState!.isOpen, isTrue);
    expect(outer, 1, reason: '子控件仅否决默认操作，未停止传播');
    veto = false;
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(outer, 1);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
    expect(outer, 2, reason: '关闭后恢复外层按键处理');
  });

  testWidgets('自动悬停仍尊重目标按键否决；切回手动模式撤销跨焦点的 Escape', (tester) async {
    final key = GlobalKey<PopupState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final child = Div(
      focusNode: focus,
      event: Event(onKeyDown: (event) => event.preventDefault()),
      child: target,
    );
    await tester.pumpWidget(host(key: key, dismissOn: const {.escape}, child: child));
    focus.requestFocus();
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byWidget(target)));
    await tester.pump(const Duration(milliseconds: 210));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(key.currentState!.isOpen, isTrue);
    focus.unfocus();
    await tester.pumpWidget(host(key: key, triggers: const {}, dismissOn: const {.escape}, child: child));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(key.currentState!.isOpen, isTrue);
    key.currentState!.close();
    await tester.pumpAndSettle();
  });

  testWidgets('元素模式默认手动，按下、点击、右键和触摸长按均可选择开启', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(key: key, builder: (_) => panel, child: target),
        ),
      ),
    );
    expect(tester.widget<Popup>(find.byKey(key)).triggers, isEmpty);
    for (final trigger in [
      PopupTrigger.pointerDown,
      PopupTrigger.click,
      PopupTrigger.rightClick,
      PopupTrigger.longPress,
    ]) {
      await tester.pumpWidget(host(key: key, triggers: {trigger}));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byWidget(target)),
        kind: trigger == .longPress ? .touch : .mouse,
        buttons: trigger == .rightClick ? kSecondaryMouseButton : kPrimaryMouseButton,
      );
      await tester.pump();
      expect(key.currentState!.isOpen, trigger == .pointerDown || trigger == .rightClick);
      if (trigger == .longPress) await tester.pump(kLongPressTimeout + const Duration(milliseconds: 1));
      await gesture.up();
      await tester.pump();
      expect(key.currentState!.isOpen, isTrue, reason: trigger.name);
      expect(tester.getBottomLeft(find.byWidget(panel)).dy, tester.getTopLeft(find.byWidget(target)).dy - 24);
      await tester.tapAt(Offset.zero);
      await tester.pump();
      expect(key.currentState!.isOpen, isTrue, reason: '元素模式不接管外部关闭');
      key.currentState!.close();
      await tester.pump();
    }
  });

  testWidgets('再次按下触发器关闭，不在松手时重开，退场中下一次点击仍能打开', (tester) async {
    final events = <bool>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            triggers: const {.click},
            dismissOn: const {.outsidePress},
            transition: const .slide(duration: Duration(milliseconds: 200)),
            onOpenChanged: events.add,
            builder: (_) => panel,
            child: target,
          ),
        ),
      ),
    );
    final anchor = tester.getCenter(find.byWidget(target));
    await tester.tapAt(anchor);
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(anchor);
    await tester.pump();
    expect(events, [true, false]);
    await pointer.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(events, [true, false]);
    await tester.tapAt(anchor);
    await tester.pumpAndSettle();
    expect(events, [true, false, true]);
    expect(find.byWidget(panel), findsOneWidget);
  });

  testWidgets('元素触发遵守子视图对悬停和点击的 preventDefault', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        triggers: const {.hover, .click},
        child: Div(
          event: Event(onPointerEnter: (e) => e.preventDefault(), onTap: (e) => e.preventDefault()),
          child: target,
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    final point = tester.getCenter(find.byWidget(target));
    await mouse.moveTo(point);
    await tester.pump(intent.openDelay);
    expect(key.currentState!.isOpen, isFalse);
    await mouse.down(point);
    await mouse.up();
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('悬停只在移动超出容差后重新等待，成功打开才开始计算显示时间', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        hoverIntent: const HoverIntent(
          openDelay: Duration(milliseconds: 100),
          moveTolerance: 5,
          showDuration: Duration(milliseconds: 200),
        ),
      ),
    );
    final point = tester.getCenter(find.byWidget(target));
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(point);
    await tester.pump(const Duration(milliseconds: 60));
    await mouse.moveTo(point + const Offset(6, 0));
    await tester.pump(const Duration(milliseconds: 60));
    await mouse.moveTo(point + const Offset(9, 0));
    await tester.pump(const Duration(milliseconds: 39));
    expect(key.currentState!.isOpen, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('悬停设备过滤、面板不可续留和按下关闭分别生效', (tester) async {
    final key = GlobalKey<PopupState>();
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: Offset.zero);
    await tester.pumpWidget(
      host(
        key: key,
        hoverIntent: const HoverIntent(devices: {.stylus}),
      ),
    );
    final point = tester.getCenter(find.byWidget(target));
    await mouse.moveTo(point);
    await tester.pump(const Duration(milliseconds: 200));
    expect(key.currentState!.isOpen, isFalse);
    await mouse.moveTo(Offset.zero);
    await tester.pumpWidget(host(key: key, hoverIntent: const HoverIntent(enterable: false)));
    await mouse.moveTo(point);
    await tester.pump(const Duration(milliseconds: 150));
    await mouse.moveTo(tester.getCenter(find.byWidget(panel)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(key.currentState!.isOpen, isFalse);
    await tester.pumpWidget(host(key: key, hoverIntent: const HoverIntent(closeOnExit: false, closeOnPress: true)));
    await mouse.moveTo(point);
    await tester.pump(const Duration(milliseconds: 150));
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(seconds: 1));
    expect(key.currentState!.isOpen, isTrue);
    await mouse.moveTo(point);
    await mouse.down(point);
    expect(key.currentState!.isOpen, isFalse);
    await mouse.up();
    await mouse.removePointer();
  });

  testWidgets('安全区域留白只在关闭等待期间延长跨越间隙的时间', (tester) async {
    final key = GlobalKey<PopupState>();
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: Offset.zero);
    await tester.pumpWidget(host(key: key, hoverIntent: const HoverIntent(safePolygonPadding: 12)));
    final rect = tester.getRect(find.byWidget(target));
    await mouse.moveTo(rect.center);
    await tester.pump(const Duration(milliseconds: 150));
    await mouse.moveTo(rect.centerRight + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 80));
    await mouse.moveTo(rect.centerRight + const Offset(10, 0));
    await tester.pump(const Duration(milliseconds: 80));
    expect(key.currentState!.isOpen, isTrue);
    await mouse.moveTo(rect.centerRight + const Offset(14, 0));
    await tester.pump(const Duration(milliseconds: 20));
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('长按以触发指针松手为计时起点，忽略其他手指，取消时立即关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        triggers: const {.longPress},
        longPressIntent: const LongPressIntent(
          openDelay: Duration(milliseconds: 80),
          showDuration: Duration(milliseconds: 100),
          startTimerOnRelease: true,
        ),
      ),
    );
    final point = tester.getCenter(find.byWidget(target));
    final finger = await tester.startGesture(point);
    await tester.pump(const Duration(milliseconds: 79));
    expect(key.currentState!.isOpen, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isTrue);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 300));
    expect(key.currentState!.isOpen, isTrue);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 99));
    expect(key.currentState!.isOpen, isTrue);
    await tester.pump(const Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isFalse);
    final second = await tester.startGesture(point);
    await tester.pump(const Duration(milliseconds: 80));
    expect(key.currentState!.isOpen, isTrue);
    await second.cancel();
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('长按容差和拒绝打开都保留子节点点击', (tester) async {
    final key = GlobalKey<PopupState>();
    var taps = 0;
    var attempts = 0;
    await tester.pumpWidget(
      host(
        key: key,
        triggers: const {.longPress},
        longPressIntent: const LongPressIntent(cancelDistance: 4),
        child: Div(
          event: Event(onTap: (_) => taps++),
          child: target,
        ),
        onOpening: (_) {
          attempts++;
          return false;
        },
      ),
    );
    final point = tester.getCenter(find.byWidget(target));
    final finger = await tester.startGesture(point);
    await finger.moveBy(const Offset(5, 0));
    await finger.moveTo(point);
    await tester.pump(kLongPressTimeout);
    await finger.up();
    expect((attempts, taps), (0, 1));
    await tester.longPressAt(point);
    expect((attempts, taps), (1, 2));
    expect(key.currentState!.isOpen, isFalse);
  });

  testWidgets('允许长按面板按时关闭，移入和按下面板均不取消计时', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      host(
        key: key,
        triggers: const {.hover, .longPress},
        longPressIntent: const LongPressIntent(
          showDuration: Duration(seconds: 1),
          keepOpenOnHover: false,
          keepOpenOnPress: false,
        ),
      ),
    );
    final finger = await tester.startGesture(tester.getCenter(find.byWidget(target)));
    await tester.pump(kLongPressTimeout);
    await finger.up();
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byWidget(panel)));
    await tester.tapAt(tester.getCenter(find.byWidget(panel)));
    await tester.pump(const Duration(seconds: 1));
    expect(key.currentState!.isOpen, isFalse);
    await mouse.removePointer();
  });

  testWidgets('子元素和弹窗长按延迟不同时，先达到延迟的一方认领，不提前触发另一方', (tester) async {
    final key = GlobalKey<PopupState>();
    var presses = 0;
    for (final delay in [50, 150]) {
      await tester.pumpWidget(
        host(
          key: key,
          triggers: const {.longPress},
          longPressIntent: LongPressIntent(openDelay: Duration(milliseconds: delay)),
          child: Div(
            event: Event(
              config: const EventConfig(longPressDelay: Duration(milliseconds: 100)),
              onLongPress: (_) => presses++,
            ),
            child: target,
          ),
        ),
      );
      final finger = await tester.startGesture(tester.getCenter(find.byWidget(target)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(key.currentState!.isOpen, delay == 50);
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      expect(presses, delay == 50 ? 0 : 1);
      expect(key.currentState!.isOpen, delay == 50);
      key.currentState!.close();
      await tester.pump();
    }
  });

  testWidgets('重新构建保留等值配置的计时，移除触发取消等待松手，手动重开不继承旧计时', (tester) async {
    final key = GlobalKey<PopupState>();
    Widget timed({bool enabled = true}) => host(
      key: key,
      triggers: enabled ? const {.longPress} : const {},
      longPressIntent: LongPressIntent(
        devices: {.touch, .stylus},
        startTimerOnRelease: true,
        showDuration: const Duration(milliseconds: 100),
      ),
    );
    await tester.pumpWidget(timed());
    final point = tester.getCenter(find.byWidget(target));
    final finger = await tester.startGesture(point);
    await tester.pump(kLongPressTimeout);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(timed());
    await tester.pump(const Duration(milliseconds: 50));
    expect(key.currentState!.isOpen, isFalse);
    final second = await tester.startGesture(point);
    await tester.pump(kLongPressTimeout);
    expect(key.currentState!.isOpen, isTrue);
    await tester.pumpWidget(timed(enabled: false));
    await second.up();
    await tester.pump(const Duration(milliseconds: 150));
    expect(key.currentState!.isOpen, isTrue);
    key.currentState!.close();
    await tester.pumpWidget(timed());
    await tester.longPressAt(point);
    key.currentState!.close();
    key.currentState!.open();
    await tester.pump(const Duration(milliseconds: 150));
    expect(key.currentState!.isOpen, isTrue);
  });

  testWidgets('长按仅对本次打开计时，按下面板取消倒计时，外部按下仍可关闭', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: key,
            triggers: const {.longPress},
            longPressIntent: const LongPressIntent(showDuration: Duration(seconds: 1)),
            dismissOn: const {.outsidePress},
            builder: (_) => panel,
            child: target,
          ),
        ),
      ),
    );
    await tester.longPressAt(tester.getCenter(find.byWidget(target)));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byWidget(panel)));
    await tester.pump(const Duration(seconds: 2));
    expect(key.currentState!.isOpen, isTrue);
    await tester.tapAt(Offset.zero);
    await tester.pump();
    expect(key.currentState!.isOpen, isFalse);
    await tester.longPressAt(tester.getCenter(find.byWidget(target)));
    await tester.pump();
    key.currentState!.close();
    key.currentState!.open();
    await tester.pump(const Duration(seconds: 2));
    expect(key.currentState!.isOpen, isTrue);
  });
}
