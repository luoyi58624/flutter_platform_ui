import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';

/// 只用一个足够长的空滚动面，隔离文字布局成本，验证公共驱动的时间与同步契约。

class _FastScrollFixture extends StatefulWidget {
  const _FastScrollFixture({super.key});

  @override
  State<_FastScrollFixture> createState() => _FastScrollFixtureState();
}

class _FastScrollFixtureState extends State<_FastScrollFixture>
    with TickerProviderStateMixin
    implements SelectionAutoScrollHost {
  final scroll = GlobalKey<ScrollState>();
  final viewportKey = GlobalKey();
  late final driver = SelectionAutoScrollController(this);
  bool active = true;
  int syncCount = 0;
  SchedulerPhase? syncPhase;
  double? offsetAtSync;

  RenderBox get viewport => viewportKey.currentContext!.findRenderObject()! as RenderBox;

  @override
  bool get isSelectionDragActive => active;

  @override
  List<SelectionScrollTarget> get autoScrollTargets => [
    SelectionScrollTarget.controller(
      controller: scroll.currentState!.position.driver,
      renderBox: () => viewport,
      viewportRect: (box) => Offset.zero & box.size,
    ),
  ];

  @override
  SelectionAutoScrollConfig get autoScrollConfig => SelectionAutoScrollConfig.mouse;

  @override
  Ticker createAutoScrollTicker(TickerCallback onTick) => createTicker(onTick);

  @override
  void syncSelectionAfterScrollDelta() {
    syncCount++;
    syncPhase = SchedulerBinding.instance.schedulerPhase;
    offsetAtSync = scroll.currentState!.offset;
  }

  void start() {
    driver.updateForDrag(viewport.localToGlobal(const Offset(100, 360)));
  }

  @override
  void dispose() {
    driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Div(
      style: Style(alignment: Alignment.topLeft),
      child: Div(
        key: viewportKey,
        style: Style(width: 200, height: 200),
        child: Scroll(
          key: scroll,
          child: [const Div(style: Style(width: 200, height: 1000000))],
        ),
      ),
    ),
  );
}

void main() {
  for (final frame in [const Duration(microseconds: 16667), const Duration(microseconds: 8333)]) {
    testWidgets('正常 ${frame.inMicroseconds}us 帧保持鼠标满速且每帧只同步一次', (tester) async {
      final key = GlobalKey<_FastScrollFixtureState>();
      await tester.pumpWidget(_FastScrollFixture(key: key));
      final state = key.currentState!;
      state.start();
      await tester.pump();

      // 60/120Hz 都按真实时长推进，不能靠压低原有最高速度隐藏慢帧。
      for (var index = 1; index <= 12; index++) {
        await tester.pump(frame);
        final expected = 60000 * frame.inMicroseconds / Duration.microsecondsPerSecond * index;
        expect(state.scroll.currentState!.offset, closeTo(expected, 0.001));
        expect(state.syncCount, index);
        expect(state.syncPhase, SchedulerPhase.postFrameCallbacks);
        expect(state.offsetAtSync, state.scroll.currentState!.offset);
      }
      state.active = false;
      state.driver.cancel();
      await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
    });
  }

  testWidgets('长帧最多积分50ms，下一帧恢复正常速度且不会补跑积压同步', (tester) async {
    final key = GlobalKey<_FastScrollFixtureState>();
    await tester.pumpWidget(_FastScrollFixture(key: key));
    final state = key.currentState!;
    state.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final before = state.scroll.currentState!.offset;
    final beforeSync = state.syncCount;

    await tester.pump(const Duration(seconds: 2));
    expect(state.scroll.currentState!.offset - before, closeTo(3000, 0.001));
    expect(state.syncCount, beforeSync + 1, reason: '长帧只消费本帧最新滚动位置，不补跑错过的帧');

    final afterLongFrame = state.scroll.currentState!.offset;
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.scroll.currentState!.offset - afterLongFrame, closeTo(960, 0.001));
    expect(state.syncCount, beforeSync + 2);
    state.active = false;
    state.driver.cancel();
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });

  testWidgets('同帧多次手动滚动合并同步，取消后丢弃排队回调且不再滚动', (tester) async {
    final key = GlobalKey<_FastScrollFixtureState>();
    await tester.pumpWidget(_FastScrollFixture(key: key));
    final state = key.currentState!;
    final pointer = state.viewport.localToGlobal(const Offset(100, 100));
    state.driver.updateForDrag(pointer, activateAutoScroll: false);
    for (var index = 1; index <= 40; index++) {
      state.scroll.currentState!.jumpTo(index * 10);
    }
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.offsetAtSync, 400);

    state.scroll.currentState!.jumpTo(500);
    state.active = false;
    state.driver.cancel();
    await tester.pump();
    expect(state.syncCount, 1);

    state.active = true;
    state.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final stoppedOffset = state.scroll.currentState!.offset;
    final stoppedSync = state.syncCount;
    state.active = false;
    state.driver.cancel();
    for (var index = 0; index < 4; index++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(state.scroll.currentState!.offset, stoppedOffset);
    expect(state.syncCount, stoppedSync);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });
}
