import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:m2_example/src/examples/switch_states.dart';
import 'package:android_ui/android_ui.dart' show AndroidSwitch;

import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();

  testWidgets('旧版三态开关：按住跟随圆心，250ms 到达另一端，禁用项不响应', (tester) async {
    final key = await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('switch')), const .new(1240, 920));
    final row = find.byType(SwitchStatesExample);
    final items = find.descendant(of: row, matching: find.byType(AndroidSwitch));
    final knobs = find.descendant(of: row, matching: find.byType(CompositedTransformTarget));
    expect(items, findsNWidgets(3));
    final origin = tester.getCenter(items.first);
    final region = Rect.fromCenter(center: origin + const .new(72, 0), width: 224, height: 64);
    Future<void> save(String state) => Evidence.save(tester, key, 'switch-row-$state', region: region, pixelRatio: 3);
    for (var i = 0; i < 3; i++) {
      expect(tester.getSize(items.at(i)), const Size.square(48));
      expect(tester.getCenter(knobs.at(i)), origin + .new([12.0, 60.0, 132.0][i], 0));
    }
    await save('idle');
    final touch = await tester.startGesture(origin);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 340));
    await save('pressed');
    await touch.up();
    await tester.pump();
    // 位置来自原版相同时间点的实测，不只检查动画的两个端点。
    for (final (ms, offset) in [(50, 9.8), (75, -.1), (75, -9.9), (50, -12.0)]) {
      await tester.pump(.new(milliseconds: ms));
      expect(tester.getCenter(knobs.first).dx - origin.dx, closeTo(offset, .15));
      if (offset.abs() < 1) await save('moving');
    }
    await tester.pumpAndSettle();
    await tester.tap(items.at(1));
    await tester.pumpAndSettle();
    expect(tester.getCenter(knobs.at(1)), origin + const .new(84, 0));
    await tester.tap(items.last, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.getCenter(knobs.last), origin + const .new(132, 0));
    await save('settled');
  }, variant: TargetPlatformVariant.only(.android));
  for (final overview in [true, false]) {
    final label = overview ? 'overview' : 'list';
    testWidgets('开关在 $label 中悬停、按住、切换、移出时保持圆形反馈', (tester) async {
      final key = await Evidence.mount(
        tester,
        GalleryApp(initialPage: overview ? null : Exhibit.all.firstWhere((e) => e.id == 'switch')),
        const Size(1280, 880),
      );
      final control = find.byType(AndroidSwitch).first;
      final thumb = find.descendant(of: control, matching: find.byType(CompositedTransformTarget)).first;
      // 用滑块的实测起止位置确定中点，不依赖内部使用哪一种动画组件。
      final start = tester.getCenter(thumb);
      final region = Rect.fromCenter(center: start, width: 108, height: 64);
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // 取轨道外四个象限，覆盖嵌套的卡片、行以及涟漪的重绘边界。
      Future<List<int>> frame(String state) async {
        await Evidence.save(tester, key, 'switch-$label-$state', region: region);
        final local = tester.getCenter(thumb) - region.topLeft;
        return (await tester.runAsync(() async {
          final image = await (boundary.debugLayer! as OffsetLayer).toImage(region);
          try {
            final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
            return [
              for (final radius in [12, 18])
                for (final dx in [-radius, radius])
                  for (final dy in [-radius, radius])
                    bytes.getUint8(((local.dy.floor() + dy) * image.width + local.dx.floor() + dx) * 4 + 1),
              bytes.getUint8((local.dy.floor() * image.width + local.dx.floor()) * 4 + 1),
            ];
          } finally {
            image.dispose();
          }
        }))!;
      }

      final idle = await frame('idle');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      final hover = await frame('hover');
      await mouse.down(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final held = await frame('pressed');
      await mouse.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final moving = await frame('moving');
      await mouse.removePointer();
      await tester.pumpAndSettle();
      final end = await frame('settled');
      final finish = tester.getCenter(thumb);
      expect((finish.dx - start.dx).abs(), closeTo(24, .01));
      final pointer = await tester.startGesture(finish);
      await pointer.moveBy(const Offset(20, 0));
      await pointer.moveBy(const .new(-8, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.getCenter(thumb).dx, closeTo((start.dx + finish.dx) / 2, .01));
      final dragging = await frame('dragging');
      expect(dragging.last, closeTo((idle.last + end.last) / 2, 2), reason: '半程停住时颜色也应停在中间');
      await pointer.cancel();
      await tester.pumpAndSettle();
      final cancelled = await frame('cancelled');
      expect(cancelled.last, end.last);
      for (var i = 0; i < 4; i++) {
        expect(hover[i], lessThan(idle[i] - 3), reason: 'hover $i: $hover');
        expect(held[i], lessThan(hover[i] - 10), reason: 'held $i: $held');
        expect(moving[i], lessThan(idle[i] - 2), reason: 'moving $i: $moving');
        expect(dragging[i], lessThan(idle[i] - 10), reason: 'drag $i: $dragging');
        expect(cancelled[i], closeTo(idle[i], 2));
        expect(end[i], closeTo(idle[i], 2));
        for (final step in [hover, held, moving, end, dragging, cancelled]) {
          expect(step[i + 4], closeTo(idle[i + 4], 1), reason: '外接矩形角不应着色: $step');
        }
      }
    });
  }

  testWidgets('关闭通知保留子项，再次开启时恢复；异步保存不阻塞其他设置', (tester) async {
    final key = await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('switch')), const Size(1240, 920));
    final choices = find.byType(AndroidSwitch);
    Finder thumb(int index) =>
        find.descendant(of: choices.at(index), matching: find.byType(CompositedTransformTarget)).first;
    final first = tester.getCenter(thumb(2));
    final second = tester.getCenter(thumb(3));
    await tester.tapAt(tester.getCenter(thumb(2)));
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb(2)).dx, first.dx + 24);
    final gesture = await tester.startGesture(tester.getCenter(thumb(0)));
    await gesture.moveBy(const Offset(-21, 0));
    await gesture.moveBy(const .new(9, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await Evidence.save(
      tester,
      key,
      'switch-list-drag',
      region: Rect.fromCenter(center: tester.getCenter(thumb(0)), width: 108, height: 64),
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidSwitch>(choices.at(1)).disabled, isFalse);
    await tester.tap(choices.first);
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidSwitch>(choices.at(2)).disabled, isTrue);
    await tester.tap(choices.at(2), warnIfMissed: false);
    await tester.pumpAndSettle();
    await Evidence.save(
      tester,
      key,
      'switch-list-disabled',
      region: Rect.fromCenter(center: tester.getCenter(thumb(2)), width: 108, height: 64),
    );
    await tester.tapAt(tester.getCenter(thumb(3)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await Evidence.save(tester, key, 'switch-list-saving');
    expect(tester.getCenter(thumb(3)), second);
    await tester.tap(choices.first);
    await tester.pump();
    expect(tester.widget<AndroidSwitch>(choices.at(2)).disabled, isFalse);
    expect(tester.getCenter(thumb(2)).dx, first.dx + 24);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb(3)).dx, second.dx + 24);
  });
}
