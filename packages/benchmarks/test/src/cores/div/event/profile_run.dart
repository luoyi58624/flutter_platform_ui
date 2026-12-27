import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'workload.dart';

/// Windows 和 Web 用同一入口、生产 binding、回放逻辑和逐笔业务校验。
final class EventProfile {
  EventProfile._(this.binding, this.div, this.listener, this.batches, this.warmup);

  static Future<String> run(Map<String, String> env) async {
    if (!kProfileMode) throw StateError('请以 --profile 编译');
    final div = switch (env['EVENT_MODE']) {
      'engine' => true,
      'flutter' => false,
      _ => throw ArgumentError('EVENT_MODE=engine 或 flutter'),
    };
    final listener = switch (env['EVENT_BASELINE'] ?? 'listener') {
      'listener' => true,
      'gesture' => false,
      _ => throw ArgumentError('EVENT_BASELINE=listener 或 gesture'),
    };
    final binding = div ? EventEngin.ensureInitialized() : WidgetsFlutterBinding.ensureInitialized();
    FlutterErrorDetails? failure;
    FlutterError.onError = (error) => failure ??= error;
    final runner = EventProfile._(
      binding,
      div,
      listener,
      int.parse(env['EVENT_BATCHES'] ?? '200'),
      int.parse(env['EVENT_WARMUP'] ?? '20'),
    );
    final cases = env['EVENT_CASES']?.split(',') ?? [...EventScene.values.map((e) => e.name), 'mouseConnected'];
    for (final name in cases) {
      final connected = name == 'mouseConnected';
      await runner._measure(connected ? EventScene.mouseTap : EventScene.values.byName(name), connected);
      if (failure != null) throw StateError(failure.toString());
    }
    return runner._rows.toString();
  }

  final WidgetsBinding binding;
  final bool div, listener;
  final int batches, warmup;
  final _rows = StringBuffer('mode,baseline,scene,batch,repeats,full,sync,start,update,end,settled\n');
  int pointer = 1000000, epoch = 0;

  /// 只在挂树、布局和核对真实命中之后计时；不依赖测试 binding 的 pump。
  Future<void> _measure(EventScene scene, bool connected) async {
    if (warmup < 1 || batches < 3) throw ArgumentError('预热至少 1 批，采样至少 3 批');
    final calls = EventCalls();
    runApp(scene.target(calls, div: div, listener: listener));
    await binding.endOfFrame.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(Duration.zero);
    final view = binding.platformDispatcher.implicitView!;
    if (EventEngin.ownsView(view.viewId) != div) throw StateError('输入域错误');
    if (listener || scene.rawPointer || scene == .tap10) {
      final hit = HitTestResult();
      binding.hitTestInView(hit, EventTrace.point, view.viewId);
      scene.verifyPath(hit.path, div);
    }
    FakeAsync(includeTimerStackTrace: false).run((clock) {
      for (var i = -warmup; i < batches; i++) {
        _batch(scene, calls, clock, i, connected);
      }
    });
  }

  /// 虚拟时钟推进计时器并排空微任务；Stopwatch 记录真实经过时间，不包含物理等待。
  void _batch(EventScene scene, EventCalls calls, FakeAsync clock, int batch, bool connected) {
    final send = binding.handlePointerEvent;
    final repeats = scene.continuous ? 4 : 32;
    final watch = Stopwatch()..start();
    var full = 0, start = 0, extra = 0, update = 0, end = 0, settled = 0;
    for (var j = 0; j < repeats; j++) {
      final t = EventTrace(scene, pointer, epoch, calls, device: 100000);
      pointer += 2;
      epoch += 1500;
      // 常驻鼠标只在第一笔预热时加入，后续每笔仍发送真实 Down / Up 并独立核对回调。
      if (t.add != null && (!connected || batch == -warmup && j == 0)) send(t.add!);
      final begin = watch.elapsedTicks;
      for (final e in t.start) {
        send(e);
      }
      start += watch.elapsedTicks - begin;
      if (t.gap != null) clock.elapse(t.gap!);
      if (t.afterGap != null) {
        final at = watch.elapsedTicks;
        send(t.afterGap!);
        extra += watch.elapsedTicks - at;
      }
      if (t.secondDown != null) {
        clock.elapse(const Duration(milliseconds: 80));
        final at = watch.elapsedTicks;
        send(t.secondDown!);
        extra += watch.elapsedTicks - at;
        clock.elapse(const Duration(milliseconds: 16));
      }
      final before = calls.updates;
      if (scene.continuous) {
        final at = watch.elapsedTicks;
        for (final e in t.updates) {
          send(e);
        }
        update += watch.elapsedTicks - at;
      }
      final delivered = calls.updates - before;
      final endAt = watch.elapsedTicks;
      for (final e in t.end) {
        send(e);
      }
      end += watch.elapsedTicks - endAt;
      clock.flushMicrotasks();
      full += watch.elapsedTicks - begin;
      final completed = (calls.taps, calls.special);
      if (t.remove != null && !connected) send(t.remove!);
      clock.elapse(const Duration(milliseconds: 600));
      settled += watch.elapsedTicks - begin;
      if (scene.continuous && delivered != EventTrace.moves * scene.listeners) {
        throw StateError('$scene 稳态收到 $delivered 次更新');
      }
      if (completed != (calls.taps, calls.special)) throw StateError('$scene 延迟补发');
      calls.verifyAndReset(scene, div, listener ? t : null);
      if (connected && batch == batches - 1 && j == repeats - 1) send(t.remove!);
    }
    if (batch < 0) return;
    final us = 1e6 / watch.frequency / repeats;
    _rows.writeln(
      [
        div ? 'engine' : 'flutter',
        listener ? 'listener' : 'gesture',
        connected ? 'mouseConnected' : scene.name,
        batch,
        repeats,
        full * us,
        (start + extra + update + end) * us,
        start * us,
        update * us / EventTrace.moves,
        end * us,
        settled * us,
      ].join(','),
    );
  }
}
