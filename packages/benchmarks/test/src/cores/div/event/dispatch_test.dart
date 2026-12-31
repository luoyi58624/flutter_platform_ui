import 'dart:io';

import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

import 'workload.dart';

/// both 用于同进程速测；正式对照分别启动 flutter 和 engine，各自安装独立的 binding。
enum _Mode { both, flutter, engine }

/// 默认测 Listener 的直接输入成本；识别器与完整手势单独测，不混算倍率。
enum _Baseline { listener, gesture }

typedef _Sample = ({double full, double sync, double down, double update, double up});

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  final mode = _Mode.values.byName(Platform.environment['EVENT_MODE'] ?? 'both');
  if (mode == .flutter) {
    AutomatedTestWidgetsFlutterBinding();
  } else {
    _Binding();
  }
  testWidgets('官方与 Div：相同输入经过 binding、真实命中、路由和回调', (tester) async {
    final baseline = _Baseline.values.byName(Platform.environment['EVENT_BASELINE'] ?? 'listener');
    final bench = _Benchmark(tester, mode, baseline);
    final filter = Platform.environment['EVENT_CASES']?.split(',');
    final cases = filter?.map(EventScene.values.byName).toList() ?? EventScene.values;
    // 首个用例会触发通用命中、手势路由和计时器的 JIT 编译。先把全组路径都跑热。
    for (final scene in cases) {
      await bench.compare(scene, prime: true);
    }
    // ignore: avoid_print
    print(
      'EVENT us/op p50,p95 | Flutter | Div | Div/Flutter(p50) | batches=${bench.batches} warmup=${bench.warmup} mode=${mode.name} baseline=${baseline.name}',
    );
    for (final scene in cases) {
      await bench.compare(scene);
    }
  });
}

class _Benchmark {
  _Benchmark(this.tester, this.mode, this.baseline);

  final _Baseline baseline;

  final WidgetTester tester;
  final _Mode mode;
  final int batches = int.parse(Platform.environment['EVENT_BATCHES'] ?? '9');
  final int warmup = int.parse(Platform.environment['EVENT_WARMUP'] ?? '4');
  int pointer = 100;
  int epoch = 0;

  Future<void> compare(EventScene scene, {bool prime = false}) async {
    if (batches < 3 || warmup < 1) throw ArgumentError('EVENT_BATCHES 至少为 3，EVENT_WARMUP 至少为 1');
    final listener = baseline == .listener;
    final samples = <bool, List<_Sample>>{false: [], true: []};
    final repeats = scene.continuous ? 2 : 8;
    // 每批重新挂载，交替 AB / BA。挂树、预建事件、断言、pump 与打印都不计时。
    final skip = prime ? 3 : warmup;
    for (var i = -skip; i < (prime ? 0 : batches); i++) {
      final sides = switch (mode) {
        .both => [i.isOdd, i.isEven],
        .flutter => const [false],
        .engine => const [true],
      };
      for (final div in sides) {
        final calls = EventCalls();
        await tester.pumpWidget(scene.target(calls, div: div, listener: listener));
        expect(EventEngin.ownsView(tester.view.viewId), div, reason: '${scene.name} 输入域');
        if (prime && i == -skip && (listener || scene.rawPointer || scene == .tap10)) {
          scene.verifyPath(tester.hitTestOnBinding(EventTrace.point).path, div);
        }
        final watch = Stopwatch();
        var startTicks = 0, extraTicks = 0, updateTicks = 0, endTicks = 0;
        for (var j = 0; j < repeats; j++) {
          final trace = EventTrace(scene, pointer, epoch, calls);
          pointer += 2;
          epoch += 1500;
          final binding = tester.binding;
          final send = binding.handlePointerEvent;
          if (trace.add != null) send(trace.add!);
          final origin = watch.elapsedTicks;
          watch.start();
          for (final event in trace.start) {
            send(event);
          }
          startTicks += watch.elapsedTicks - origin;
          if (trace.gap != null) {
            // 虚拟时钟，保留识别器实际的 timer 调度，不睡眠也不强制绘制。
            await binding.delayed(trace.gap!);
          }
          // 同步统计只包围实际 send，不把测试时钟、计时器等待和微任务算成派发。
          if (trace.afterGap != null) {
            final at = watch.elapsedTicks;
            send(trace.afterGap!);
            extraTicks += watch.elapsedTicks - at;
          }
          if (scene == EventScene.doubleTap) {
            await binding.delayed(const Duration(milliseconds: 80));
            final at = watch.elapsedTicks;
            send(trace.secondDown!);
            extraTicks += watch.elapsedTicks - at;
            await binding.delayed(const Duration(milliseconds: 16));
          }
          final before = calls.updates;
          if (scene.continuous) {
            final begin = watch.elapsedTicks;
            for (final event in trace.updates) {
              send(event);
            }
            updateTicks += watch.elapsedTicks - begin;
          }
          final delivered = calls.updates - before;
          final endAt = watch.elapsedTicks;
          for (final event in trace.end) {
            send(event);
          }
          endTicks += watch.elapsedTicks - endAt;
          // 结清本次竞技场微任务，避免把上一笔的工作推给另一方。
          await binding.delayed(Duration.zero);
          watch.stop();
          if (scene.continuous) {
            expect(delivered, EventTrace.moves * scene.listeners, reason: '${scene.name} div=$div 稳态更新');
          }
          final completed = (calls.taps, calls.special);
          if (trace.remove != null) send(trace.remove!);
          // 排空视觉保持和连击窗口，并检查没有迟到的单击。
          await binding.delayed(const Duration(milliseconds: 600));
          expect((calls.taps, calls.special), completed, reason: '${scene.name} div=$div 延迟补发');
          calls.verifyAndReset(scene, div, listener ? trace : null);
        }
        if (i >= 0) {
          final us = 1e6 / watch.frequency / repeats;
          samples[div]!.add((
            full: watch.elapsedTicks * us,
            sync: (startTicks + extraTicks + updateTicks + endTicks) * us,
            down: startTicks * us,
            update: updateTicks * us / EventTrace.moves,
            up: endTicks * us,
          ));
        }
      }
    }

    if (prime) return;

    void report(String unit, double Function(_Sample) get) {
      final flutter = samples[false]!.map(get).toList()..sort();
      final div = samples[true]!.map(get).toList()..sort();
      double median(List<double> values) => (values[(batches - 1) ~/ 2] + values[batches ~/ 2]) / 2;
      String stats(List<double> values) => values.isEmpty
          ? 'n/a'
          : '${median(values).toStringAsFixed(2)},${values[(batches * .95).ceil() - 1].toStringAsFixed(2)}';
      // 双指起止时机和已起拖的 Cancel 终态不同，只有同一段稳定 Move 可作倍率对照。
      final comparable = listener || unit == 'update' || (!scene.twoFingers && !scene.dragCancel);
      final comparison = mode == .both && comparable && median(flutter) > 0
          ? '${(median(div) / median(flutter)).toStringAsFixed(2)}x'
          : 'n/a';
      // ignore: avoid_print
      print('EVENT ${scene.name}.$unit | ${stats(flutter)} | ${stats(div)} | $comparison');
    }

    report('full', (s) => s.full);
    if (listener) report('sync', (s) => s.sync);
    if (scene.rawPointer || scene == .tap || scene == .cancel || listener && !scene.continuous) {
      report('down', (s) => s.down);
      report(scene == .cancel ? 'cancel' : 'up', (s) => s.up);
    }
    if (scene.dragCancel) report('cancel', (s) => s.up);
    if (scene.continuous) report('update', (s) => s.update);
  }
}
