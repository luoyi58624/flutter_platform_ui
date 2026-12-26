import 'dart:async';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget shell({required ScrollController controller, required Future<void> Function() onRefresh}) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: const Style(alignment: Alignment.topLeft),
        child: SizedBox(
          width: 300,
          height: 400,
          child: Scroll.sliver(
            controller: controller,
            onRefresh: onRefresh,
            refresher: const IosRefresher(triggerExtent: 100),
            slivers: [
              SliverList(
                children: [
                  for (var i = 0; i < 40; i++)
                    SizedBox(key: ValueKey('ios-refresh-row-$i'), height: 40, child: const SizedBox.shrink()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Finder spinnerFinder() => find.byWidgetPredicate((widget) => widget.runtimeType.toString() == '_IosRefreshSpinner');

  testWidgets('armed 即起转但不触发，松手才触发', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var refreshCount = 0;
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async => refreshCount++));
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    // 越阈值需要大手指行程（bouncing 摩擦 + trigger 100）。
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // 仍按住未松手：越过 100 阈值 → armed → spinner 已在旋转（官方 armed
    // 相位视觉语义保留），但 onRefresh 不得起跑——刷新恒等松手。
    expect(spinnerFinder(), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue, reason: 'armed 未松手 spinner 必须已起转（官方 armed 相位视觉）');
    expect(refreshCount, 0, reason: '拉到距离不直接刷新，恒等松手');

    await gesture.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(refreshCount, 1, reason: '松手才触发，且只触发一次');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('armed 后拉回阈值内再松手：不触发（刷新承诺可撤销）', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var refreshCount = 0;
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async => refreshCount++));
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(refreshCount, 0);
    // 反向拉回到阈值内（bouncing 回收 1:1 跟手，收回大半行程）。
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(0, -48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(refreshCount, 0, reason: 'armed 拉回阈值内松手不得触发刷新');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('停靠：刷新期内容落在指示器下方（60px 间隙），完成后送回 0', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    late void Function() completeRefresh;
    await tester.pumpWidget(
      shell(
        controller: controller,
        onRefresh: () {
          final completer = Completer<void>();
          completeRefresh = completer.complete;
          return completer.future;
        },
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    // 松手后刷新 Sliver 停靠到 60 像素——内容停靠在
    // 指示器下方（官方 sliver 占位语义），首行 top == 停靠间隙 60。
    // spinner repeat 动画在跑，pumpAndSettle 永不静止——手动泵足 spring。
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.position.pixels, 0.0, reason: '刷新间隙由 Sliver 占位，滚动位置留在边界内');
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('ios-refresh-row-0'))).dy,
      closeTo(60.0, 1.0),
      reason: '内容首行落在指示器下方',
    );
    expect(spinnerFinder(), findsOneWidget);

    // 完成：撤停靠交还 bouncing 弹簧把内容送回真实边界（速度连续，精确
    // 落点带 overdamped 长尾），间隙塌缩、指示器移除。
    completeRefresh();
    await tester.pump();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.position.pixels, closeTo(0.0, 0.1));
    expect(spinnerFinder(), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('触觉时机：armed 相变不震，松手激活刷新才 mediumImpact', (tester) async {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments as String);
      return null;
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}));
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(haptics, isEmpty, reason: 'armed 相变不震（官方 armed 即震不跟随）');

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(haptics, ['HapticFeedbackType.mediumImpact'], reason: '松手激活刷新的一刻 mediumImpact');
    // spinner repeat 动画在跑，pumpAndSettle 永不静止——手动泵完流程。
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(haptics, hasLength(1), reason: '整个流程只震一次');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('指示器钉在间隙顶部 16px（官方 margin），直径 28', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}));
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final rect = tester.getRect(spinnerFinder());
    expect(rect.height, closeTo(28.0, 0.1), reason: '官方 radius 14 → 直径 28');
    expect(rect.top, closeTo(16.0, 1.0), reason: '官方 _kActivityIndicatorMargin = 16，钉顶部不居中漂移');
    await gesture.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('finishing 首帧不突缩：满尺寸连续缩小（官方 radius×progress 突缩不跟随）', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    late void Function() completeRefresh;
    await tester.pumpWidget(
      shell(
        controller: controller,
        onRefresh: () {
          final completer = Completer<void>();
          completeRefresh = completer.complete;
          return completer.future;
        },
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    for (var i = 0; i < 14; i++) {
      await gesture.moveBy(const Offset(0, 48));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('ios-refresh-row-0'))).dy,
      closeTo(60.0, 0.5),
      reason: '前置条件：停靠已收束',
    );

    Div spinnerBox() => tester.widget<Div>(find.ancestor(of: spinnerFinder(), matching: find.byType(Div)).first);

    completeRefresh();
    await tester.pump();
    // finishing 首帧：pulled == refreshingExtent → scale 1.0 → 无 transform。
    // 官方 done 相位按 pulled/trigger 归一，首帧半径 1.0→0.6 突缩——不跟随。
    expect(spinnerBox().style?.transform, isNull, reason: 'finishing 首帧 spinner 突缩（官方瑕疵回归）');
    // 中段：间隙塌缩过半 → 等比缩小已生效（transform 出现）。
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(spinnerBox().style?.transform, isNotNull, reason: '收起中段 spinner 必须随间隙等比缩小');
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(spinnerFinder(), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
