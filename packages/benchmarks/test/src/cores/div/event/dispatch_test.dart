import 'dart:io';

import 'package:core_widgets/cores.dart' show Div, EventEngin;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/src/cores/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as native show GestureDetector, Listener, MouseRegion;
import 'package:flutter_test/flutter_test.dart';

part 'targets.dart';
part 'trace.dart';

/// 单击类按一次完整交互计时；连续类另测起手后的稳定输入。
enum _Case {
  tap,
  tapPhases,
  mouseTap,
  secondary,
  doubleTap,
  longPress,
  cancel,
  raw,
  raw10,
  horizontal,
  vertical,
  tapDrag,
  pan,
  pinch,
  panZoom,
  hover,
  wheel;

  bool get continuous => index >= raw.index;
  bool get rawPointer => this == raw || this == raw10;
  int get depth => this == raw10 ? 10 : 1;
}

typedef _Sample = ({double full, double down, double update, double up});

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  testWidgets('官方与 Div：相同输入经过 binding、真实命中、路由和回调', (tester) async {
    final bench = _Benchmark(tester);
    final filter = Platform.environment['EVENT_CASES']?.split(',');
    final cases = filter?.map(_Case.values.byName).toList() ?? _Case.values;
    // 首个用例会触发通用命中、手势路由和计时器的 JIT 编译。先把全组路径都跑热。
    for (final scene in cases) {
      await bench.compare(scene, prime: true);
    }
    // ignore: avoid_print
    print('EVENT us/op p50,p95 | Flutter | Div | Div/Flutter(p50) | batches=${bench.batches} warmup=${bench.warmup}');
    for (final scene in cases) {
      await bench.compare(scene);
    }
  });
}

class _Benchmark {
  _Benchmark(this.tester);

  final WidgetTester tester;
  final int batches = int.parse(Platform.environment['EVENT_BATCHES'] ?? '9');
  final int warmup = int.parse(Platform.environment['EVENT_WARMUP'] ?? '4');
  int pointer = 100;
  int epoch = 0;

  Future<void> compare(_Case scene, {bool prime = false}) async {
    if (batches < 3 || warmup < 1) throw ArgumentError('EVENT_BATCHES 至少为 3，EVENT_WARMUP 至少为 1');
    final samples = <bool, List<_Sample>>{false: [], true: []};
    final repeats = scene.continuous ? 2 : 8;
    // 每批重新挂载，交替 AB / BA。挂树、预建事件、断言、pump 与打印都不计时。
    final skip = prime ? 3 : warmup;
    for (var i = -skip; i < (prime ? 0 : batches); i++) {
      for (final div in [i.isOdd, i.isEven]) {
        final calls = _Calls();
        Widget? target;
        for (var level = 0; level < scene.depth; level++) {
          target = div ? Div(event: calls.div(scene), child: target) : calls.flutter(scene, target);
        }
        if (div) target = EventEngin.root(child: target!);
        // 一次 pump 直接换树；key 保证相邻两批碰巧同侧时也不会复用识别器。
        await tester.pumpWidget(Directionality(key: UniqueKey(), textDirection: .ltr, child: target!));
        final watch = Stopwatch();
        var startTicks = 0, updateTicks = 0, endTicks = 0;
        for (var j = 0; j < repeats; j++) {
          final trace = _Trace(scene, pointer, epoch, calls);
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
          if (trace.afterGap != null) send(trace.afterGap!);
          if (scene == _Case.doubleTap) {
            await binding.delayed(const Duration(milliseconds: 80));
            send(trace.secondDown!);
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
            expect(delivered, _Trace.moves * scene.depth, reason: '${scene.name} div=$div 稳态更新');
          }
          final completed = (calls.taps, calls.special);
          if (trace.remove != null) send(trace.remove!);
          // 排空视觉保持和连击窗口，并检查没有迟到的单击。
          await binding.delayed(const Duration(milliseconds: 600));
          expect((calls.taps, calls.special), completed, reason: '${scene.name} div=$div 延迟补发');
          calls.verifyAndReset(scene, div);
        }
        if (i >= 0) {
          final us = 1e6 / watch.frequency / repeats;
          samples[div]!.add((
            full: watch.elapsedTicks * us,
            down: startTicks * us,
            update: updateTicks * us / _Trace.moves,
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
      String stats(List<double> values) =>
          '${median(values).toStringAsFixed(2)},${values[(batches * .95).ceil() - 1].toStringAsFixed(2)}';
      final ratio = median(div) / median(flutter);
      final comparison = scene == _Case.pinch && unit == 'full' ? 'n/a' : '${ratio.toStringAsFixed(2)}x';
      // ignore: avoid_print
      print('EVENT ${scene.name}.$unit | ${stats(flutter)} | ${stats(div)} | $comparison');
    }

    report('full', (s) => s.full);
    if (scene.rawPointer || scene == .tap || scene == .cancel) {
      report('down', (s) => s.down);
      report(scene == .cancel ? 'cancel' : 'up', (s) => s.up);
    }
    if (scene.continuous) report('update', (s) => s.update);
  }
}
