import 'dart:async';

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show LoadingWidget, Switch;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';
import 'support/ripple_frame.dart';

void main() {
  final control = find.descendant(
    of: find.byType(Switch),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
  );
  Finder getThumb() => find.byWidgetPredicate((w) => w is CompositedTransformTarget);

  testWidgets('释放后的波纹跟随动画滑块，不停在按下位置', (tester) async {
    await tester.pumpWidget(AndroidTestHost.build(Switch()));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(Switch)));
    await tester.pump(Duration(milliseconds: 40));
    await gesture.up();
    await tester.pump();
    await tester.pump(Duration(milliseconds: 120));
    final wave = find.byWidgetPredicate(
      (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
    );
    expect(wave, findsOneWidget);
    expect((tester.getCenter(wave) - tester.getCenter(getThumb())).distance, lessThan(1));
    await tester.pumpAndSettle();
    expect(wave, findsNothing);
  });

  testWidgets('原版开关的 34 是静止可见宽度：圆心对齐 24×14 轨道两端，点击热区仍为 48', (tester) async {
    for (final direction in TextDirection.values) {
      final model = ValueNotifier(false);
      await tester.pumpWidget(
        AndroidTestHost.build(
          Switch(modelValue: model),
          direction: direction,
          brightness: .dark,
        ),
      );
      expect(tester.getSize(find.byType(Switch)), Size(48, 48));
      final center = tester.getCenter(find.byType(Switch));
      final start = tester.getCenter(getThumb());
      final sign = direction == .ltr ? 1.0 : -1.0;
      final track = find.byWidgetPredicate((w) => w is Div && w.style?.borderRadius != null && w.style?.width == null);
      final rail = Rect.fromCenter(center: center, width: 24, height: 14);
      expect(tester.getRect(track), rail);
      expect(tester.getSize(getThumb()), const Size.square(20));
      expect(start, center - .new(sign * 12, 0));
      expect(rail.expandToInclude(tester.getRect(getThumb())).width, 34);
      // 轨道及按压圆以外仍是热区。
      await tester.tapAt(center + const Offset(22, 22));
      await tester.pumpAndSettle();
      final end = tester.getCenter(getThumb());
      expect(end, center + .new(sign * 12, 0));
      expect(tester.getRect(track), rail);
      expect(rail.expandToInclude(tester.getRect(getThumb())).width, 34);
      expect(model.value, isTrue);
      await tester.pumpWidget(SizedBox());
      model.dispose();
    }
  });

  testWidgets('异步等待保留焦点与原位、禁止重复提交，成功后才移动', (tester) async {
    final completion = Completer<void>();
    final model = ValueNotifier(false);
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    var calls = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Switch(
          modelValue: model,
          focusNode: focus,
          onChanged: (_) {
            calls++;
            return completion.future;
          },
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    final start = tester.getCenter(getThumb());
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byType(LoadingWidget), findsOneWidget);
    expect(model.value, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.getCenter(getThumb()), start);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(calls, 1);
    completion.complete();
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(find.byType(LoadingWidget), findsNothing);
    expect(tester.getCenter(getThumb()).dx, start.dx + 24);
  });

  testWidgets('表单初值、回写和重置复用基础模型，局部轨道主题保留状态样式', (tester) async {
    final data = <String, dynamic>{'enabled': true};
    await tester.pumpWidget(
      AndroidTestHost.build(
        Form(
          model: data,
          child: FormItem(
            prop: 'enabled',
            child: Switch(
              style: .new(
                vars: {Tokens.switchControl: SwitchThemeData(trackStyle: .new(bgColor: .new(0xff123456)))},
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.renderObject<RenderDiv>(control).semantics!.properties.toggled, isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(data['enabled'], isFalse);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderDiv>(control).semantics!.properties.toggled, isTrue);
  });

  testWidgets('禁用开关无波纹和语义动作；主题可独立定制轨道和滑块', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        Switch(
          disabled: true,
          value: true,
          style: .new(
            vars: {
              Tokens.switchControl: SwitchThemeData(
                thumbStyle: .new(onDisabled: .new(bgColor: .new(0xff112233))),
              ),
            },
          ),
        ),
      ),
    );
    expect(tester.renderObject<RenderDiv>(control).semantics!.properties.onTap, isNull);
    await tester.tap(find.byType(Switch), warnIfMissed: false);
    await tester.pump();
    expect(find.byType(LoadingWidget), findsNothing);
    final thumb = tester.renderObject<RenderDiv>(find.descendant(of: getThumb(), matching: find.byType(Div)).first);
    expect(thumb.committedResolvedStyle.box.bgColor, Color(0xff112233));
  });

  for (final direction in TextDirection.values) {
    testWidgets('主题滑块过宽时保留圆形反馈和真实行程 $direction', (tester) async {
      for (final (width, side, travel) in [(48.0, 20.0, 24.0), (20.0, 16.0, 4.0)]) {
        final changes = <bool>[];
        await tester.pumpWidget(
          RippleFrame.host(
            Directionality(
              textDirection: direction,
              child: SizedBox(
                width: width,
                child: Switch(
                  style: .new(
                    vars: {
                      Tokens.switchControl: SwitchThemeData(thumbStyle: .new(width: 34, onSelected: .new(width: 43))),
                    },
                  ),
                  onChanged: changes.add,
                ),
              ),
            ),
          ),
        );
        final start = tester.getRect(getThumb());
        expect(start.size, Size.square(side));
        final idle = await RippleFrame.capture(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.moveTo(start.center);
        await tester.pumpAndSettle();
        Future<void> checkHalo(Offset center) async {
          final frame = await RippleFrame.capture(tester);
          for (final sign in [-1.0, 1.0]) {
            expect(frame.difference(idle, center + Offset(12 * sign, -12)), greaterThan(5));
            expect(frame.difference(idle, center + Offset(18 * sign, -18)), isZero);
          }
        }

        await checkHalo(start.center);
        final delta = Offset(direction == .ltr ? travel : -travel, 0);
        await mouse.down(start.center);
        await mouse.moveBy(delta * .75);
        await tester.pump();
        expect(tester.getRect(getThumb()), start.shift(delta * .75));
        await checkHalo(start.center + delta * .75);
        expect(changes, isEmpty);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(getThumb()), start.shift(delta));
        expect(changes, [true]);
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('窄开关按真实滑块行程跟手，大热区不拉长行程 $direction', (tester) async {
      for (final (width, side, travel) in [(20.0, 16.0, 4.0), (32.0, 20.0, 12.0), (96.0, 20.0, 24.0)]) {
        final changes = <bool>[];
        await tester.pumpWidget(
          AndroidTestHost.build(
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: width,
                child: Switch(onChanged: changes.add),
              ),
            ),
            direction: direction,
          ),
        );
        final box = tester.getRect(find.byType(Switch));
        final thumb = tester.getRect(getThumb());
        expect(box.size, Size(width, 48));
        expect(thumb.size, Size.square(side));
        expect(box.intersect(thumb), thumb);
        final delta = Offset(direction == .ltr ? travel : -travel, 0);
        final mouse = await tester.startGesture(thumb.center, kind: PointerDeviceKind.mouse);
        await mouse.moveBy(delta * .75);
        await tester.pump();
        expect(tester.getCenter(getThumb()), thumb.center + delta * .75);
        expect(changes, isEmpty);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(getThumb()), thumb.shift(delta));
        expect(box.intersect(tester.getRect(getThumb())), thumb.shift(delta));
        expect(changes, [true]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('滑块贴住指针，取消回弹；拖过中点一次，不叠加点击 $direction', (tester) async {
      final model = ValueNotifier(false);
      addTearDown(model.dispose);
      final changes = <bool>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          Switch(modelValue: model, onChanged: changes.add),
          direction: direction,
        ),
      );
      final origin = tester.getCenter(getThumb());
      final dx = direction == .ltr ? 1.0 : -1.0;
      final gesture = await tester.startGesture(origin);
      await gesture.moveBy(Offset(dx * 20, 0));
      await tester.pump();
      expect(tester.getCenter(getThumb()).dx, closeTo(origin.dx + dx * 20, .01));
      expect(model.value, isFalse);
      await gesture.moveBy(Offset(-8 * dx, 0));
      await tester.pump();
      expect(tester.getCenter(getThumb()).dx, closeTo(origin.dx + dx * 12, .01));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.getCenter(getThumb()), origin);
      expect(changes, isEmpty);

      final next = await tester.startGesture(origin);
      await next.moveBy(.new(dx * 13, 0));
      await tester.pump();
      expect(tester.getCenter(getThumb()), origin + .new(dx * 13, 0));
      expect(changes, isEmpty);
      await next.up();
      await tester.pumpAndSettle();
      expect(tester.getCenter(getThumb()).dx, closeTo(origin.dx + dx * 24, .01));
      expect(changes, [true]);
      expect(model.value, isTrue);
    });
  }

  testWidgets('双指交接后不会把开关锁在拖动预览', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(AndroidTestHost.build(Switch(onChanged: changes.add)));
    final origin = tester.getCenter(getThumb());
    final first = await tester.startGesture(origin);
    await first.moveBy(const Offset(20, 0));
    await tester.pump();
    final second = await tester.startGesture(tester.getCenter(getThumb()));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    expect(tester.getCenter(getThumb()), origin);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(changes, [true]);
  });

  testWidgets('减少动画时切换不滞留在半途，异步确认前回到原位', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    final completion = Completer<void>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Switch(modelValue: model, onChanged: (_) => completion.future),
        ),
      ),
    );
    final origin = tester.getCenter(getThumb());
    final gesture = await tester.startGesture(origin);
    await gesture.moveBy(const Offset(28, 0));
    await tester.pump();
    expect(tester.getCenter(getThumb()).dx, origin.dx + 24);
    await gesture.up();
    await tester.pump();
    expect(tester.getCenter(getThumb()), origin);
    expect(model.value, isFalse);
    expect(find.byType(LoadingWidget), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.getCenter(getThumb()), origin);
    completion.complete();
    // 未决期间没有动画帧，先排空 Future 的微任务，再检查确认后的第一帧。
    await tester.idle();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(tester.getCenter(getThumb()).dx, origin.dx + 24);
    expect(model.value, isTrue);
    await tester.pumpAndSettle();
  });
}
