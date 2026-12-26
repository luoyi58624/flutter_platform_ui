import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

/// Material 2 风格下拉刷新专项测试（对齐官方 androidx SwipeRefreshLayout）：
/// - moveSpinner 位移公式（视口外滑入 / 线性段 / 弹弓张力段 / 停靠位）
/// - DRAG_RATE=0.5 阻尼下的触发阈值
/// - stretch 互斥：指尖拉出期零越界通知；惯性触顶不拉指示器、越界带速度
///   下发给 stretch indicator 吸收（官方 EdgeEffect.onAbsorb）
/// - 完成收起 = 停靠位原地缩小（缓起缓收，非突然消失），不上滑
/// - Progress 的跟手进度、666ms 收拢段和不确定进度
void main() {
  const viewportWidth = 300.0;

  Widget shell({
    required ScrollController controller,
    required Future<void> Function() onRefresh,
    List<OverscrollNotification>? overscrolls,
  }) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: const Style(alignment: Alignment.topLeft),
        child: SizedBox(
          width: viewportWidth,
          height: 400,
          child: NotificationListener<OverscrollNotification>(
            onNotification: (n) {
              overscrolls?.add(n);
              return false;
            },
            child: Scroll.sliver(
              refresher: const AndroidRefresher(),
              controller: controller,
              onRefresh: onRefresh,
              slivers: [
                SliverList(
                  children: [
                    for (var i = 0; i < 40; i++)
                      SizedBox(key: ValueKey('row-$i'), height: 40, child: const SizedBox.shrink()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  final spinnerFinder = find.byWidgetPredicate((widget) => widget.runtimeType.toString() == '_AndroidRefreshSpinner');

  Progress ring(WidgetTester tester) => tester.widget<Progress>(find.byType(Progress));

  double startTurns(WidgetTester tester) {
    final transform = tester.renderObject(find.byType(Progress)).getTransformTo(null);
    return (math.atan2(transform.entry(1, 0), transform.entry(0, 0)) / (2 * math.pi) - .25) % 1;
  }

  /// 先取得拖动，再收回预热位移，让后续 moveBy 表示确定的净拉距。
  /// 当前宿主会消费起手帧位移，旧宿主则整帧丢弃，故需在夹具中归零。
  Future<TestGesture> startPull(WidgetTester tester) async {
    final gesture = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.touch);
    await gesture.moveBy(const Offset(0, kTouchSlop + 1));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(0, -(kTouchSlop + 1)));
    await tester.pump(const Duration(milliseconds: 16));
    return gesture;
  }

  testWidgets('位移公式：视口外滑入 → 线性段 → 弹弓张力段 → 停靠 → 原地缩小收起', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var refreshCount = 0;
    late void Function() completeRefresh;
    await tester.pumpWidget(
      shell(
        controller: controller,
        onRefresh: () {
          refreshCount++;
          final completer = Completer<void>();
          completeRefresh = completer.complete;
          return completer.future;
        },
      ),
    );
    await tester.pump();
    expect(spinnerFinder, findsNothing);

    final gesture = await startPull(tester);

    // 原始拉距 40 → 阻尼后 20 → dragPercent 0.3125 → travel = -40 + 20 = -20
    // （卡片一半还在视口外）；前 40% 行程无弧无箭头。
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 16));
    var topLeft = tester.getTopLeft(spinnerFinder);
    expect(topLeft.dy, closeTo(-20.0, 2.0));
    expect(topLeft.dx, closeTo((viewportWidth - 40) / 2, 1.0));
    expect(ring(tester).value, 0);
    expect(ring(tester).foregroundPainter, isNull);

    // 原始拉距 90 → 阻尼后 45 → travel = 5；adjusted = (0.703-0.4)*5/3 ≈ 0.505
    // → 弧 0.404 圈、箭头 0.505 倍；未达阈值 → 30% 透明度包装层在场。
    await gesture.moveBy(const Offset(0, 50));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(spinnerFinder).dy, closeTo(5.0, 2.0));
    expect(ring(tester).value, closeTo(0.404, 0.015));
    expect(ring(tester).style?.borderRadius, BorderRadius.zero);
    expect(ring(tester).foregroundPainter, isNotNull);
    expect(find.byWidgetPredicate((w) => w is Div && w.style?.opacity == 0.3), findsOneWidget);

    // 原始拉距 240 → 阻尼后 120：dragPercent=1，extraOS=56 → tension 段
    // travel = -40 + 64 + 64*((0.875/4)-(0.875/4)²)*2*2 = 67.75；armed 后
    // 透明度包装层声明转 1.0；rotation 按官方公式 ≈ 0.4168 圈。
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(spinnerFinder).dy, closeTo(67.75, 2.5));
    expect(ring(tester).value, closeTo(0.8, 0.01));
    expect(startTurns(tester), closeTo(0.4168, 0.01));
    expect(find.byWidgetPredicate((w) => w is Div && w.style?.opacity == 0.3), findsNothing);

    // 松手：armed → refreshing，200ms 停靠到 travel = 64 - 40 = 24。
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(refreshCount, 1);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getTopLeft(spinnerFinder).dy, closeTo(24.0, 1.5));

    // 收拢后由 Progress 接管不确定进度，保留原来的圆环尺寸。
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
    expect(ring(tester).shape, ProgressShape.circle);
    expect(ring(tester).value, isNull);
    expect(ring(tester).foregroundPainter, isNull);
    expect(ring(tester).strokeWidth, 2.5);
    expect(ring(tester).style?.borderRadius, BorderRadius.zero);
    expect(tester.getSize(find.byType(Progress)), const Size.square(20));
    final canvas = find.descendant(of: find.byType(Progress), matching: find.byType(CustomPaint));
    expect(tester.getSize(canvas), const Size.square(20));

    // 完成：finishing = 卡片钉在停靠位原地缩小（中心不动、scale < 1），不上滑。
    // 缩小用几何断言（topLeft 向 center 收拢的比例即有效 scale）：Div 的
    // paint transform 不进 RenderBox.getTransformTo 的合成矩阵。
    // 曲线是缓起缓收（easeInOutSine）：40ms 时仍近满尺寸（突然消失回归），
    // 110ms 时已明显缩小，150ms 后移除。
    completeRefresh();
    await tester.pump(); // whenComplete → finishing 状态落地
    await tester.pump(Duration.zero); // 执行零延时完成态 Timer，并建立 ticker 起始帧。
    await tester.pump(const Duration(milliseconds: 40));
    double visualScale() => (tester.getCenter(spinnerFinder).dx - tester.getTopLeft(spinnerFinder).dx) / 20.0;
    expect(tester.getCenter(spinnerFinder).dy, closeTo(24.0 + 20.0, 2.0));
    expect(visualScale(), greaterThan(0.7));
    await tester.pump(const Duration(milliseconds: 70));
    expect(tester.getCenter(spinnerFinder).dy, closeTo(24.0 + 20.0, 2.0));
    expect(visualScale(), lessThan(0.4));

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 16));
    expect(spinnerFinder, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('阈值阻尼：原始拉距 100（阻尼后 50 < 64）不触发，130（65 > 64）触发', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var refreshCount = 0;
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async => refreshCount++));
    await tester.pump();

    var gesture = await startPull(tester);
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(refreshCount, 0);
    // 未达标：滑回视口外收起。
    expect(spinnerFinder, findsNothing);

    gesture = await startPull(tester);
    await gesture.moveBy(const Offset(0, 130));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(refreshCount, 1);
    // 收尾：完成收起动画。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('回收语义：上拖先让指示器回位，列表纹丝不动；完全回位后才滚动', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}));
    await tester.pump();

    // 下拉 100（拉出 100），再上拖 60：官方 onNestedPreScroll 语义下这 60
    // 全部喂指示器回位（拉出 100→40），pixels 必须仍是 0。
    final gesture = await startPull(tester);
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 16));
    final pulledTop = tester.getTopLeft(spinnerFinder).dy;
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.position.pixels, 0.0);
    expect(spinnerFinder, findsOneWidget);
    // 指示器确实回移了（travel 随拉出减少而上移）。
    expect(tester.getTopLeft(spinnerFinder).dy, lessThan(pulledTop));

    // 继续上拖 80：先耗尽剩余 40 拉出（回位到 idle），余量 40 才进列表。
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 16));
    expect(spinnerFinder, findsNothing);
    expect(controller.position.pixels, closeTo(40.0, 1.0));

    // 回位后再下拖回到顶：普通滚动恢复正常，滚回 0 后重新进入拉出。
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.position.pixels, 0.0);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 16));
    expect(spinnerFinder, findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('取消收回：松手瞬间弧与箭头清空，空指示器 30% 透明滑回（官方 finishSpinner 取消分支）', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}));
    await tester.pump();

    final gesture = await startPull(tester);
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 16));
    expect(ring(tester).value, greaterThan(0.0));
    expect(ring(tester).foregroundPainter, isNotNull);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // canceling：官方 setStartEndTrim(0,0) + setArrowEnabled(false) —— 本帧
    // 弧与箭头即清空，空指示器仍在场（滑回中）且保持 30% 透明。
    expect(spinnerFinder, findsOneWidget);
    expect(ring(tester).value, 0);
    expect(ring(tester).foregroundPainter, isNull);
    expect(find.byWidgetPredicate((w) => w is Div && w.style?.opacity == 0.3), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    expect(spinnerFinder, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('松手后立即收拢箭头，弧线在 12 点处接入不确定进度', (tester) async {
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

    final gesture = await startPull(tester);
    await gesture.moveBy(const Offset(0, 240));
    await tester.pump(const Duration(milliseconds: 16));
    expect(ring(tester).foregroundPainter, isNotNull);

    await gesture.up();
    await tester.pump();
    // 前 166ms 收起箭头，此时停靠动画仍在进行。
    await tester.pump(const Duration(milliseconds: 100));
    expect(ring(tester).value, closeTo(.68, .01));
    expect(ring(tester).foregroundPainter, isNotNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(ring(tester).foregroundPainter, isNull);

    await tester.pump(const Duration(milliseconds: 465));
    expect(startTurns(tester), closeTo(.75, .005));
    expect(ring(tester).value, closeTo(0, .005));
    await tester.pump(const Duration(milliseconds: 50));
    expect(ring(tester).value, isNull);
    expect(ring(tester).foregroundPainter, isNull);

    completeRefresh();
    await tester.pump();
    await tester.pump(Duration.zero); // 执行零延时完成态 Timer，并建立 ticker 起始帧。
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(spinnerFinder, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('stretch 互斥：指尖拉出期零越界通知（不激活过度动画）', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final overscrolls = <OverscrollNotification>[];
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}, overscrolls: overscrolls));
    await tester.pump();

    // 从列表中部一路拖到顶再继续拉出：边缘前正常滚动、越过边缘进指示器，
    // 全程不得派发 OverscrollNotification（stretch 不与刷新指示器同时激活）。
    controller.jumpTo(60);
    await tester.pump();
    final gesture = await startPull(tester);
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.position.pixels, 0.0);
    expect(spinnerFinder, findsOneWidget);
    // 拉出 = 200 - 60(滚动消耗) = 140 > 128 → armed
    expect(overscrolls, isEmpty);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(overscrolls, isEmpty);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('惯性触顶：越界带速度下发（stretch 吸收冲击），指示器不拉出', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final overscrolls = <OverscrollNotification>[];
    await tester.pumpWidget(shell(controller: controller, onRefresh: () async {}, overscrolls: overscrolls));
    await tester.pump();
    controller.jumpTo(400);
    await tester.pump();

    // 快速下滑 fling → 松手 ballistic 冲向顶部。
    await tester.fling(find.byType(Scroll), const Offset(0, 300), 3000);
    // 泵到弹道触顶。
    for (var i = 0; i < 60 && overscrolls.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // 触顶越界必须以带速度的通知交给 stretch indicator（EdgeEffect.onAbsorb），
    // 而不是无声钉在边界；指示器不因惯性拉出。
    expect(overscrolls, isNotEmpty);
    expect(overscrolls.first.velocity.abs(), greaterThan(0.0));
    expect(controller.position.pixels, 0.0);
    expect(spinnerFinder, findsNothing);
    await tester.pumpAndSettle();
    expect(spinnerFinder, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
