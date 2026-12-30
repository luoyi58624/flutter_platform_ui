import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show Scroll, AndroidSlider;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  final clip = find.byKey(const Key('clip'));
  final rate = find.byKey(const Key('rate'));
  final volume = find.byKey(const Key('volume'));
  final reset = find.byKey(const Key('reset-clip'));

  Finder thumb(Finder control, [int index = 0]) =>
      find.descendant(of: control, matching: find.byKey(ValueKey('slider-thumb-$index')));

  Future<void> mount(WidgetTester tester, {bool narrow = false}) async {
    await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('slider'), initialDark: narrow, initialRtl: narrow),
      narrow ? const Size(320, 760) : const Size(1240, 920),
      scale: narrow ? 1.5 : 1,
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  }

  testWidgets('连续拖动音量只刷新读数，三个滑块、重置按钮和播放时长配置保持不变', (tester) async {
    await mount(tester);
    final model = tester.widget<AndroidSlider<double>>(volume).modelValue!;
    final stable = [clip, rate, volume, reset, GalleryFind.text('播放时长 1:36'), GalleryFind.text('1.25×')];
    final before = [for (final f in stable) tester.widget(f)];
    final start = tester.getCenter(thumb(volume));
    final extent = tester.getSize(volume).width - tester.getSize(thumb(volume)).width;
    final drag = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
    for (final delta in [35.0, 74.0, 118.0]) {
      await drag.moveTo(start + Offset(delta, 0));
      await tester.pump();
      // 首个越过阈值的移动也要立刻生效，不能等第二次 move 才跟上指针。
      expect(tester.getCenter(thumb(volume)).dx, closeTo(start.dx + delta, .01));
      expect(model.value, closeTo(70 + delta * 100 / extent, .01));
      expect(GalleryFind.text('${model.value.round()}%'), findsOneWidget);
      for (var i = 0; i < stable.length; i++) {
        expect(tester.widget(stable[i]), same(before[i]));
      }
    }
    await drag.up();
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(model.value, 70);
    expect(GalleryFind.text('70%'), findsOneWidget);
  });

  for (final rtl in [false, true]) {
    testWidgets('区间与倍速分别改变播放时长，重置恢复两端 · ${rtl ? "320 宽大字 RTL" : "桌面"}', (tester) async {
      await mount(tester, narrow: rtl);
      final range = tester.widget<AndroidSlider<List<double>>>(clip).modelValue!;
      final speed = tester.widget<AndroidSlider<double>>(rate).modelValue!;
      final start = tester.getCenter(thumb(clip));
      final end = tester.getCenter(thumb(clip, 1));
      final direction = rtl ? -1.0 : 1.0;
      expect((end.dx - start.dx) * direction, greaterThan(0));
      final readout = GalleryFind.text('0:30 – 2:30');
      expect(tester.widget<Text>(readout).style!.direction, TextDirection.ltr);
      expect(tester.getRect(clip).contains(tester.getCenter(thumb(clip, 1))), isTrue);
      // 拖动终点到原录音末尾；起点不变，速度不影响端点对应的时间。
      final drag = await tester.startGesture(end);
      await drag.moveBy(Offset(tester.getSize(clip).width * direction * .4, 0));
      await tester.pump();
      expect(range.value, [30, 240]);
      expect(GalleryFind.text('播放时长 2:48'), findsOneWidget);
      await drag.up();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(thumb(rate)));
      await tester.pump();
      await tester.sendKeyEvent(rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(speed.value, 1.5);
      expect(GalleryFind.text('播放时长 2:20'), findsOneWidget);
      expect(range.value, [30, 240]);
      await Scroll.reveal(tester.element(reset));
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(range.value, [30, 150]);
      expect(speed.value, 1.25);
      expect(GalleryFind.text('播放时长 1:36'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('读屏区分起止端点，调节一秒与倍速各自按实际步长更新', (tester) async {
    await mount(tester);
    final first = tester.getSemantics(thumb(clip));
    expect(first.value, '开始 0:30');
    expect(first.getSemanticsData().increasedValue, '开始 0:31');
    expect(tester.getSemantics(thumb(clip, 1)).value, '结束 2:30');
    expect(tester.getSemantics(volume).value, '音量 70%');
    first.owner!.performAction(first.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('0:31 – 2:30'), findsOneWidget);
    final speed = tester.getSemantics(rate);
    expect(speed.value, '速度 1.25 倍');
    expect(speed.getSemanticsData().decreasedValue, '速度 1 倍');
    speed.owner!.performAction(speed.id, SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('播放时长 1:59'), findsOneWidget);
  });
}
