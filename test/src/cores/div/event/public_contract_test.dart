import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/div/event/shape.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../../../../support/layout.dart';
import '../support/dispatcher_test_host.dart';
import '../support/el_test_app.dart';
import '../support/view_test_api.dart';
import '../support/widget_test_host.dart';

void main() {
  setUp(EventDispatcher.debugReset);

  group('事件模型复制与合并', () {
    test('复制保留省略字段，显式 null 清空配置与回调，数值接受整数', () {
      void tap(ElEventDetails _) {}
      const config = ElEventConfig(tapCancelDistance: 12, ignoreDoubleTapDelay: true);
      final event = ElEvent(config: config, onTap: tap, cursor: SystemMouseCursors.click);

      final copied = event.copyWith(cursor: null);
      expect(identical(copied.config, config), isTrue);
      expect(identical(copied.onTap, tap), isTrue);
      expect(copied.cursor, isNull);
      expect(event.copyWith(config: null, onTap: null).config, isNull);
      expect(event.copyWith(config: null, onTap: null).onTap, isNull);
      expect(config.copyWith(tapCancelDistance: 20).tapCancelDistance, 20.0);
      expect(config.copyWith(tapCancelDistance: null).tapCancelDistance, isNull);
      expect(config.copyWith().ignoreDoubleTapDelay, isTrue);
    });

    test('copyWith 与 merge 保留每组回调的具体参数类型', () {
      void pointer(ElPointerEventDetails e) {}
      void panZoom(ElPanZoomEventDetails e) {}
      void tap(ElTapEventDetails e) {}
      void longPress(ElLongPressEventDetails e) {}
      void drag(ElDragEventDetails e) {}
      void scale(ElScaleEventDetails e) {}
      void key(ElKeyEventDetails e) {}
      void focus(ElFocusEventDetails e) {}
      void pointerCancel(PointerCancelEvent e) {}
      void tapCancel(PointerEvent? e) {}
      void cancel(PointerEvent e) {}

      final copied = ElEvent().copyWith(
        onPointerMove: pointer,
        onPointerPanZoomUpdate: panZoom,
        onTap: tap,
        onLongPress: longPress,
        onDragStart: drag,
        onScaleUpdate: scale,
        onKeyDown: key,
        onBlur: focus,
        onPointerCancel: pointerCancel,
        onTapCancel: tapCancel,
        onDragCancel: cancel,
        onScaleCancel: cancel,
      );
      final event = ElEvent().merge(copied);
      expect(event.onPointerMove, same(pointer));
      expect(event.onPointerPanZoomUpdate, same(panZoom));
      expect(event.onTap, same(tap));
      expect(event.onLongPress, same(longPress));
      expect(event.onDragStart, same(drag));
      expect(event.onScaleUpdate, same(scale));
      expect(event.onKeyDown, same(key));
      expect(event.onBlur, same(focus));
      expect(event.onPointerCancel, same(pointerCancel));
      expect(event.onTapCancel, same(tapCancel));
      expect(event.onDragCancel, same(cancel));
      expect(event.onScaleCancel, same(cancel));
      expect(() => copied.copyWith(onTap: drag), throwsA(isA<TypeError>()));
    });

    test('合并递归保留配置并覆盖新声明，设备集合整体替换', () {
      void tap(ElEventDetails _) {}
      void blur(ElEventDetails _) {}
      final event = ElEvent(
        config: const ElEventConfig(
          keyboardActivation: .enter,
          tapCancelDistance: 12,
          dragDevices: {PointerDeviceKind.mouse},
        ),
        onTap: tap,
        cursor: SystemMouseCursors.click,
      );
      final merged = event.merge(
        ElEvent(
          config: const ElEventConfig(ignoreDoubleTapDelay: true, dragDevices: {PointerDeviceKind.touch}),
          onBlur: blur,
        ),
      );

      expect(merged.config!.tapCancelDistance, 12);
      expect(merged.config!.keyboardActivation, ElKeyboardActivation.enter);
      expect(merged.config!.ignoreDoubleTapDelay, isTrue);
      expect(merged.config!.dragDevices, {PointerDeviceKind.touch});
      expect(identical(merged.onTap, tap), isTrue);
      expect(identical(merged.onBlur, blur), isTrue);
      expect(merged.cursor, SystemMouseCursors.click);
      expect(identical(event.merge(null), event), isTrue);
    });
  });

  group('ElEvent flags', () {
    test('hasAnyCallback is false on empty event, true with any handler', () {
      expect(const ElEvent().hasAnyCallback, isFalse);
      expect(ElEvent(onTap: (_) {}).hasAnyCallback, isTrue);
      expect(ElEvent(onPointerEnter: (_) {}).hasAnyCallback, isTrue);
      expect(ElEvent(onKeyDown: (_) {}).hasAnyCallback, isTrue);
      expect(ElEvent(onFocus: (_) {}).hasAnyCallback, isTrue);
    });

    test('hasTapLikeCallback covers tap/down/up/double/triple/longPress only', () {
      expect(ElEvent(onTap: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onTapDown: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onTapUp: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onDoubleTap: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onDoubleTapDown: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onTripleTap: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onTripleTapDown: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onLongPress: (_) {}).hasTapLikeCallback, isTrue);
      expect(ElEvent(onPointerDown: (_) {}).hasTapLikeCallback, isFalse);
      expect(ElEvent(onDragStart: (_) {}).hasTapLikeCallback, isFalse);
      expect(ElEvent(onFocus: (_) {}).hasTapLikeCallback, isFalse);
    });
  });

  testWidgets('只更新 cursor 不打断已按下的鼠标侧键', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final phases = <String>[];
    host.leafDispatcher.event = ElEvent(
      cursor: SystemMouseCursors.click,
      onSecondaryTapDown: (_) => phases.add('secondaryTapDown'),
      onSecondaryTapUp: (_) => phases.add('secondaryTapUp'),
      onSecondaryTap: (_) => phases.add('secondaryTap'),
    );
    host.dispatch(PointerDownEvent(pointer: 61, kind: .mouse, buttons: kSecondaryButton, position: Offset(20, 20)));
    host.leafDispatcher.event = host.leafDispatcher.event!.copyWith(cursor: SystemMouseCursors.text);
    host.dispatch(PointerUpEvent(pointer: 61, kind: .mouse, position: Offset(20, 20)));
    expect(phases, ['secondaryTapDown', 'secondaryTapUp', 'secondaryTap']);
  });

  group('声明位图', () {
    test('每个监听单独声明时都能区分，包括两个轴向的拖拽', () {
      final declarations = [
        ElEvent(onPointerEnter: (_) {}),
        ElEvent(onPointerHover: (_) {}),
        ElEvent(onPointerExit: (_) {}),
        ElEvent(onPointerDown: (_) {}),
        ElEvent(onPointerMove: (_) {}),
        ElEvent(onPointerUp: (_) {}),
        ElEvent(onPointerCancel: (_) {}),
        ElEvent(onPointerPanZoomStart: (_) {}),
        ElEvent(onPointerPanZoomUpdate: (_) {}),
        ElEvent(onPointerPanZoomEnd: (_) {}),
        ElEvent(onPointerSignal: (_) {}),
        ElEvent(onTapDown: (_) {}),
        ElEvent(onTapUp: (_) {}),
        ElEvent(onTap: (_) {}),
        ElEvent(onDoubleTap: (_) {}),
        ElEvent(onDoubleTapDown: (_) {}),
        ElEvent(onTripleTap: (_) {}),
        ElEvent(onTripleTapDown: (_) {}),
        ElEvent(onSecondaryTapDown: (_) {}),
        ElEvent(onSecondaryTapUp: (_) {}),
        ElEvent(onSecondaryTap: (_) {}),
        ElEvent(onTertiaryTapDown: (_) {}),
        ElEvent(onTertiaryTapUp: (_) {}),
        ElEvent(onTertiaryTap: (_) {}),
        ElEvent(onForwardTapDown: (_) {}),
        ElEvent(onForwardTapUp: (_) {}),
        ElEvent(onForwardTap: (_) {}),
        ElEvent(onBackTapDown: (_) {}),
        ElEvent(onBackTapUp: (_) {}),
        ElEvent(onBackTap: (_) {}),
        ElEvent(onLongPress: (_) {}),
        ElEvent(onTapCancel: (_) {}),
        ElEvent(onDragDown: (_) {}),
        ElEvent(onDragStart: (_) {}),
        ElEvent(onDragUpdate: (_) {}),
        ElEvent(onDragEnd: (_) {}),
        ElEvent(onDragCancel: (_) {}),
        ElEvent(onVerticalDragStart: (_) {}),
        ElEvent(onVerticalDragUpdate: (_) {}),
        ElEvent(onVerticalDragEnd: (_) {}),
        ElEvent(onVerticalDragCancel: (_) {}),
        ElEvent(onHorizontalDragStart: (_) {}),
        ElEvent(onHorizontalDragUpdate: (_) {}),
        ElEvent(onHorizontalDragEnd: (_) {}),
        ElEvent(onHorizontalDragCancel: (_) {}),
        ElEvent(onScaleStart: (_) {}),
        ElEvent(onScaleUpdate: (_) {}),
        ElEvent(onScaleEnd: (_) {}),
        ElEvent(onScaleCancel: (_) {}),
        ElEvent(onRotationUpdate: (_) {}),
        ElEvent(onKeyDown: (_) {}),
        ElEvent(onKeyRepeat: (_) {}),
        ElEvent(onKeyUp: (_) {}),
        ElEvent(onFocus: (_) {}),
        ElEvent(onBlur: (_) {}),
      ];
      final shapes = declarations.map((event) => event.shape).toSet();
      expect(shapes, hasLength(55));
      expect(shapes, isNot(contains(EventShape.none)));
      expect(const ElEvent().shape, EventShape.none);
    });

    test('ElEvent 的相等性只看声明了哪些回调，不看闭包', () {
      expect(ElEvent(onTap: (_) {}), ElEvent(onTap: (_) {}));
      expect(ElEvent(onTap: (_) {}).hashCode, ElEvent(onTap: (_) {}).hashCode);
      expect(ElEvent(onTap: (_) {}), isNot(ElEvent(onTapDown: (_) {})));
      expect(ElEvent(onDragStart: (_) {}), isNot(ElEvent(onHorizontalDragStart: (_) {})));
      expect(ElEvent(onHorizontalDragStart: (_) {}), isNot(ElEvent(onVerticalDragStart: (_) {})));
    });

    test('共享声明复用位图，修改副本不会影响另一宿主', () {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final event = ElEvent(onTap: (_) {});
      final shape = event.shape;
      final hash = event.hashCode;
      for (final dispatcher in host.dispatchers) {
        dispatcher.event = event;
        expect(dispatcher.hitTestSelf(Offset.zero), isTrue);
      }
      for (var index = 0; index < 3; index++) {
        expect(event.hasAnyCallback, isTrue);
        expect(event.hasDragCallback, isFalse);
        expect(event, ElEvent(onTap: (_) {}));
        expect(event.hashCode, hash);
        expect(identical(event.shape, shape), isTrue);
      }

      host.rootDispatcher.event = event.copyWith(onTap: null, onVerticalDragUpdate: (_) {});
      expect(host.rootDispatcher.event!.shape.wantsTap(kPrimaryButton), isFalse);
      expect(host.rootDispatcher.event!.hasDragCallback, isTrue);
      expect(host.leafDispatcher.event!.hasDragCallback, isFalse);
      expect(host.leafDispatcher.event!.shape.wantsTap(kPrimaryButton), isTrue);
      expect(identical(host.leafDispatcher.event!.shape, shape), isTrue);
    });

    test('子类覆盖的回调来源变化后，能力查询仍实时生效', () {
      final event = _DynamicCallbackEvent();
      expect(event.hasAnyCallback, isFalse);
      event.tap = (_) {};
      expect(event.hasAnyCallback, isTrue);
      expect(event.shape.wantsTap(kPrimaryButton), isTrue);
      expect(event, ElEvent(onTap: (_) {}));
      expect(event.hashCode, ElEvent(onTap: (_) {}).hashCode);
      event.tap = null;
      expect(event.hasAnyCallback, isFalse);
      expect(event.shape.wantsTap(kPrimaryButton), isFalse);
      expect(event, ElEvent());
    });

    test('每项识别配置都影响相等性，设备集合忽略顺序', () {
      final event = ElEvent(onTap: (_) {});
      final variants = <String, ElEvent>{
        'behavior': event.copyWith(behavior: HitTestBehavior.translucent),
        'cursor': event.copyWith(cursor: SystemMouseCursors.click),
        'doubleTapInterval': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(doubleTapInterval: Duration(milliseconds: 400)),
        ),
        'ignoreDoubleTapDelay': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(ignoreDoubleTapDelay: true),
        ),
        'longPressDelay': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(longPressDelay: Duration(milliseconds: 600)),
        ),
        'longPressDevices': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(longPressDevices: {PointerDeviceKind.touch}),
        ),
        'longPressCancelDistance': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(longPressCancelDistance: 12),
        ),
        'tapCancelDistance': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(tapCancelDistance: 20),
        ),
        'delayTouchDown': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(delayTouchDown: Duration(milliseconds: 50)),
        ),
        'delayTouchUp': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(delayTouchUp: Duration(milliseconds: 200)),
        ),
        'keyboardActivation': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(keyboardActivation: ElKeyboardActivation.button),
        ),
        'keyRepeatInterval': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(keyRepeatInterval: Duration(milliseconds: 200)),
        ),
        'dragStartDistance': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(dragStartDistance: 10),
        ),
        'dragDevices': event.copyWith(
          config: (event.config ?? const ElEventConfig()).copyWith(dragDevices: {PointerDeviceKind.mouse}),
        ),
      };
      for (final entry in variants.entries) {
        expect(event == entry.value, isFalse, reason: entry.key);
        expect(entry.value == event, isFalse, reason: entry.key);
      }
      final first = event.copyWith(
        config: (event.config ?? const ElEventConfig()).copyWith(
          dragDevices: {PointerDeviceKind.mouse, PointerDeviceKind.touch},
        ),
      );
      final reordered = event.copyWith(
        config: (event.config ?? const ElEventConfig()).copyWith(
          dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
        ),
      );
      expect(first, reordered);
      expect(first.hashCode, reordered.hashCode);
    });

    test('点击候选按按键分组，长按与连击从位图派生', () {
      final empty = ElEvent().shape;
      expect(empty.isNotEmpty, isFalse);
      expect(empty.gesture, isFalse);
      expect(empty.maxTaps, 1);
      expect(empty.wantsTap(kPrimaryButton), isFalse);

      final tap = ElEvent(onTap: (_) {}).shape;
      expect(tap.wantsTap(kPrimaryButton), isTrue);
      expect(tap.wantsTap(kSecondaryButton), isFalse);
      expect(tap.gesture, isTrue);
      expect(tap.longPressOnly, isFalse);
      expect(ElEvent(onTapCancel: (_) {}).shape.wantsTap(kPrimaryButton), isTrue);

      final longPress = ElEvent(onLongPress: (_) {}).shape;
      expect(longPress.wantsTap(kPrimaryButton), isTrue);
      expect(longPress.longPressOnly, isTrue);
      expect(ElEvent(onLongPress: (_) {}, onTapCancel: (_) {}).shape.longPressOnly, isFalse);

      final secondary = ElEvent(onSecondaryTapDown: (_) {}).shape;
      expect(secondary.wantsTap(kSecondaryButton), isTrue);
      expect(secondary.wantsTap(kPrimaryButton), isFalse);
      expect(secondary.gesture, isTrue);
      expect(ElEvent(onTertiaryTap: (_) {}).shape.wantsTap(kTertiaryButton), isTrue);
      expect(ElEvent(onForwardTapUp: (_) {}).shape.wantsTap(kForwardMouseButton), isTrue);
      expect(ElEvent(onBackTap: (_) {}).shape.wantsTap(kBackMouseButton), isTrue);
      expect(tap.wantsTap(kPrimaryButton | kSecondaryButton), isFalse);

      expect(ElEvent(onDoubleTapDown: (_) {}).shape.maxTaps, 2);
      expect(ElEvent(onDoubleTap: (_) {}, onTripleTap: (_) {}).shape.maxTaps, 3);

      // 原始指针、键盘与焦点回调不参加手势竞技场。
      for (final event in [ElEvent(onPointerDown: (_) {}), ElEvent(onKeyDown: (_) {}), ElEvent(onFocus: (_) {})]) {
        expect(event.shape.isNotEmpty, isTrue);
        expect(event.shape.gesture, isFalse);
      }
    });

    test('拖拽按组承接轴向，缩放与换形比较从位图派生', () {
      final down = ElEvent(onDragDown: (_) {}).shape;
      expect(down, isNot(EventShape.none));
      expect(down.drag, isFalse);
      expect(down.gesture, isTrue);

      final pan = ElEvent(onDragUpdate: (_) {}).shape;
      expect(pan.pan, isTrue);
      expect(pan.drag, isTrue);
      expect(pan.acceptsDrag(Axis.horizontal), isTrue);
      expect(pan.acceptsDrag(Axis.vertical), isTrue);

      final horizontal = ElEvent(onHorizontalDragEnd: (_) {}).shape;
      expect(horizontal.pan, isFalse);
      expect(horizontal.drag, isTrue);
      expect(horizontal.gesture, isTrue);
      expect(horizontal.acceptsDrag(Axis.horizontal), isTrue);
      expect(horizontal.acceptsDrag(Axis.vertical), isFalse);
      expect(horizontal, isNot(ElEvent(onDragEnd: (_) {}).shape));
      expect(horizontal, isNot(ElEvent(onVerticalDragEnd: (_) {}).shape));
      expect(ElEvent(onHorizontalDragEnd: (_) {}).hasDragCallback, isTrue);
      expect(ElEvent(onDragDown: (_) {}).hasDragCallback, isFalse);

      final scale = ElEvent(onRotationUpdate: (_) {}).shape;
      expect(scale.scale, isTrue);
      expect(scale.gesture, isTrue);
      expect(pan.scale, isFalse);

      // 增减拖拽不算点击识别条件变化，增减连击才算。
      final tap = ElEvent(onTap: (_) {}).shape;
      expect(tap.sameDiscrete(ElEvent(onTap: (_) {}, onDragStart: (_) {}).shape), isTrue);
      expect(tap.sameDiscrete(ElEvent(onTap: (_) {}, onVerticalDragStart: (_) {}).shape), isTrue);
      expect(tap.sameDiscrete(ElEvent(onTap: (_) {}, onDoubleTap: (_) {}).shape), isFalse);
      expect(tap.sameDiscrete(ElEvent(onTap: (_) {}, onKeyDown: (_) {}).shape), isFalse);
      expect(scale.sameScale(ElEvent(onRotationUpdate: (_) {}, onTap: (_) {}).shape), isTrue);
      expect(scale.sameScale(tap), isFalse);
    });
  });

  group('preventDefault', () {
    testWidgets('preventDefault toggles defaultPrevented for caller to read', (tester) async {
      bool? sawPrevented;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTap: (e) {
              expect(e.defaultPrevented, isFalse);
              e.preventDefault();
              sawPrevented = e.defaultPrevented;
            },
          ),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(sawPrevented, isTrue);
    });
  });

  testWidgets('PUBLIC-META-1: LongPress preserves pointer-down metadata', (tester) async {
    Object? originalEvent;
    int? buttons;
    Offset? position;
    await pumpEventView(
      tester,
      ElView(
        style: eventTestDefaultStyle,
        event: .new(
          config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
          onLongPress: (event) {
            originalEvent = event.originalEvent;
            buttons = event.buttons;
            position = event.globalPosition;
          },
        ),
      ),
    );

    final gesture = await tester.startGesture(const Offset(40, 40), pointer: 42, buttons: kPrimaryButton);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.up();
    await tester.pump();

    expect(originalEvent, isA<PointerDownEvent>());
    expect((originalEvent! as PointerDownEvent).pointer, 42);
    expect(buttons, kPrimaryButton);
    expect(position, const Offset(40, 40));
  });

  testWidgets('PUBLIC-META-2: side taps preserve their raw pointer events', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final originalEvents = <String, Object?>{};
    host.leafDispatcher.event = ElEvent(
      onSecondaryTapDown: (event) => originalEvents['secondaryTapDown'] = event.originalEvent,
      onSecondaryTapUp: (event) => originalEvents['secondaryTapUp'] = event.originalEvent,
      onSecondaryTap: (event) => originalEvents['secondaryTap'] = event.originalEvent,
      onTertiaryTapDown: (event) => originalEvents['tertiaryTapDown'] = event.originalEvent,
      onTertiaryTapUp: (event) => originalEvents['tertiaryTapUp'] = event.originalEvent,
      onTertiaryTap: (event) => originalEvents['tertiaryTap'] = event.originalEvent,
    );

    const secondaryDown = PointerDownEvent(
      pointer: 21,
      position: Offset(20, 20),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    const secondaryUp = PointerUpEvent(pointer: 21, position: Offset(20, 20), kind: PointerDeviceKind.mouse);
    const tertiaryDown = PointerDownEvent(
      pointer: 22,
      position: Offset(30, 20),
      kind: PointerDeviceKind.mouse,
      buttons: kTertiaryButton,
    );
    const tertiaryUp = PointerUpEvent(pointer: 22, position: Offset(30, 20), kind: PointerDeviceKind.mouse);
    host.dispatch(secondaryDown);
    host.dispatch(secondaryUp);
    host.dispatch(tertiaryDown);
    host.dispatch(tertiaryUp);

    expect(originalEvents['secondaryTapDown'], same(secondaryDown));
    expect(originalEvents['secondaryTapUp'], same(secondaryUp));
    expect(originalEvents['secondaryTap'], same(secondaryUp));
    expect(originalEvents['tertiaryTapDown'], same(tertiaryDown));
    expect(originalEvents['tertiaryTapUp'], same(tertiaryUp));
    expect(originalEvents['tertiaryTap'], same(tertiaryUp));
  });

  group('ElTapEventDetails.tapCount', () {
    testWidgets('single onTap reports tapCount 1', (tester) async {
      int? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onTap: (event) => captured = event.tapCount),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(captured, 1);
    });

    testWidgets('onDoubleTap reports tapCount 2', (tester) async {
      int? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDoubleTap: (event) => captured = event.tapCount),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle();
      expect(captured, 2);
    });

    testWidgets('onDoubleTap preserves second-down metadata', (tester) async {
      Object? originalEvent;
      int? buttons;
      int? tapCount;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onDoubleTap: (event) {
              originalEvent = event.originalEvent;
              buttons = event.buttons;
              tapCount = event.tapCount;
            },
          ),
        ),
      );

      await tester.tapAt(const Offset(30, 30), pointer: 31, buttons: kPrimaryButton);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(30, 30), pointer: 32, buttons: kPrimaryButton);
      await tester.pumpAndSettle();

      expect(originalEvent, isA<PointerDownEvent>());
      expect((originalEvent! as PointerDownEvent).pointer, 32);
      expect(buttons, kPrimaryButton);
      expect(tapCount, 2);
    });

    test('onTripleTap reports tapCount 3', () {
      int? captured;
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      host.leafDispatcher.event = ElEvent(onTripleTap: (event) => captured = event.tapCount);

      void sendTap(Duration at) {
        host.dispatch(PointerDownEvent(position: const Offset(3, 4), timeStamp: at));
        host.dispatch(PointerUpEvent(position: const Offset(3, 4), timeStamp: at));
      }

      sendTap(Duration.zero);
      sendTap(const Duration(milliseconds: 50));
      sendTap(const Duration(milliseconds: 100));
      expect(captured, 3);
    });

    testWidgets('TapDown and TapUp always report tapCount 0', (tester) async {
      final downCounts = <int>[];
      final upCounts = <int>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTapDown: (event) => downCounts.add(event.tapCount),
            onTapUp: (event) => upCounts.add(event.tapCount),
          ),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(downCounts, <int>[0]);
      expect(upCounts, <int>[0]);
    });
  });

  group('MouseTracker public surface', () {
    testWidgets('onEnter/onExit are null without matching callbacks', (tester) async {
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onTap: (_) {}),
        ),
      );
      final box = tester.renderObject(find.byType(ElView)) as MouseTrackerAnnotation;
      expect(box.onEnter, isNull);
      expect(box.onExit, isNull);
      expect(box.validForMouseTracker, isFalse);
      expect(box.cursor, MouseCursor.defer);
    });

    testWidgets('validForMouseTracker is false without event', (tester) async {
      await pumpEventView(tester, ElView(style: eventTestDefaultStyle));
      final box = tester.renderObject(find.byType(ElView)) as MouseTrackerAnnotation;
      expect(box.validForMouseTracker, isFalse);
    });

    testWidgets('onPointerEnter makes MouseTracker annotation valid', (tester) async {
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onPointerEnter: (_) {}),
        ),
      );
      final box = tester.renderObject(find.byType(ElView)) as MouseTrackerAnnotation;
      expect(box.validForMouseTracker, isTrue);
    });

    testWidgets('onPointerExit makes MouseTracker annotation valid', (tester) async {
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onPointerExit: (_) {}),
        ),
      );
      final box = tester.renderObject(find.byType(ElView)) as MouseTrackerAnnotation;
      expect(box.validForMouseTracker, isTrue);
    });
  });

  test('PUBLIC-SHAPE-1: hitTestSelf follows the current event callback shape', () {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    expect(host.leafDispatcher.hitTestSelf(Offset.zero), isFalse);
    host.leafDispatcher.event = const ElEvent();
    expect(host.leafDispatcher.hitTestSelf(Offset.zero), isFalse);
    host.leafDispatcher.event = ElEvent(onTap: (_) {});
    expect(host.leafDispatcher.hitTestSelf(Offset.zero), isTrue);
  });

  test('PUBLIC-FOCUS-1: notifyFocusChanged exposes focus and blur reasons', () {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final phases = <String>[];
    final reasons = <ElFocusReason?>[];
    host.leafDispatcher.event = ElEvent(
      onFocus: (event) {
        phases.add('focus');
        reasons.add(event.focusReason);
      },
      onBlur: (event) {
        phases.add('blur');
        reasons.add(event.focusReason);
      },
    );

    host.leafDispatcher.notifyFocusChanged(true, reason: ElFocusReason.keyboard);
    host.leafDispatcher.notifyFocusChanged(false, reason: ElFocusReason.lifecycle);

    expect(phases, ['focus', 'blur']);
    expect(reasons, <ElFocusReason?>[ElFocusReason.keyboard, ElFocusReason.lifecycle]);
  });

  testWidgets('PUBLIC-FOCUS-2: Tab traversal skips only traversal-disabled targets', (tester) async {
    final first = FocusNode(debugLabel: 'first');
    final skipped = FocusNode(debugLabel: 'skipped', skipTraversal: true);
    final second = FocusNode(debugLabel: 'second');
    final third = FocusNode(debugLabel: 'third');
    addTearDown(first.dispose);
    addTearDown(skipped.dispose);
    addTearDown(second.dispose);
    addTearDown(third.dispose);

    await tester.pumpWidget(
      ElTestApp(
        home: ElTestScaffold(
          body: FocusTraversalGroup(
            child: TestFrame(
              alignment: Alignment.topLeft,
              child: Row(
                children: <Widget>[
                  ElView(style: eventTestDefaultStyle, focusNode: first),
                  ElView(style: eventTestDefaultStyle, focusNode: skipped),
                  ElView(style: eventTestDefaultStyle, focusNode: second),
                  ElView(style: eventTestDefaultStyle, focusNode: third),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    expect(skipped.hasPrimaryFocus, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(third.hasPrimaryFocus, isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);

    skipped.requestFocus();
    await tester.pump();
    expect(skipped.hasPrimaryFocus, isTrue, reason: 'skipTraversal 仅影响遍历，不禁止程序聚焦');
  });
}

class _DynamicCallbackEvent extends ElEvent {
  ElEventHandler? tap;

  @override
  ElEventHandler? get onTap => tap;
}
