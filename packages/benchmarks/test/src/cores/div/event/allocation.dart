import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Service;
import 'dart:io';
import 'dart:isolate';

import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'workload.dart';

/// 仅用于独立 Profile 进程。分配探针不进入计时入口，也不修改引擎。
Future<void> main() async {
  final env = Platform.environment;
  final file = File(env['EVENT_OUTPUT']!)..createSync(exclusive: true);
  try {
    if (!kProfileMode) throw StateError('请使用 Profile 模式');
    final engine = switch (env['EVENT_MODE']) {
      'engine' => true,
      'flutter' => false,
      _ => throw ArgumentError('EVENT_MODE'),
    };
    final listener = switch (env['EVENT_BASELINE']) {
      'listener' => true,
      'gesture' => false,
      _ => throw ArgumentError('EVENT_BASELINE'),
    };
    final binding = engine ? EventEngin.ensureInitialized() : WidgetsFlutterBinding.ensureInitialized();
    FlutterErrorDetails? error;
    FlutterError.onError = (details) => error ??= details;
    final scenes = env['EVENT_CASES']?.split(',') ?? [...EventScene.values.map((e) => e.name), 'mouseConnected'];
    final run = _Allocation(binding, engine, listener);
    final rows = StringBuffer();
    // 复用现有首挂基准的独立进程；其 5 秒上限覆盖整个会话。
    for (var i = 0; i < scenes.length; i += 5) {
      final probe = await _Probe.open();
      try {
        for (final scene in scenes.skip(i).take(5)) {
          final row = await run.measure(scene, probe);
          if (error != null) throw StateError(error.toString());
          rows.writeln(jsonEncode(row));
        }
      } finally {
        await probe.close();
      }
    }
    file.writeAsStringSync(rows.toString(), flush: true);
  } catch (e, stack) {
    file.writeAsStringSync('ERROR: $e\n$stack', flush: true);
    exit(1);
  }
  exit(0);
}

class _Allocation {
  _Allocation(this.binding, this.engine, this.listener);

  final WidgetsBinding binding;
  final bool engine, listener;
  final calls = EventCalls();
  int pointer = 1000000;

  Future<Map<String, Object>> measure(String name, _Probe probe) async {
    final connected = name == 'mouseConnected';
    final scene = connected ? EventScene.mouseTap : EventScene.values.byName(name);
    runApp(scene.target(calls, div: engine, listener: listener));
    await binding.endOfFrame.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(Duration.zero);
    final id = binding.platformDispatcher.implicitView!.viewId;
    if (EventEngin.ownsView(id) != engine) throw StateError('输入域错误');
    if (listener || scene.rawPointer || scene == .tap10) {
      final hit = HitTestResult();
      binding.hitTestInView(hit, EventTrace.point, id);
      scene.verifyPath(hit.path, engine);
    }
    // 两侧使用相同批量；十层点击每笔有十个识别器，避免测量中途 GC。
    final count = switch (scene) {
      .raw100 || .rawLeaf100 => 1,
      .tap10 => 12,
      _ => scene.continuous ? 3 : 48,
    };
    PointerRemovedEvent? disconnect;
    Future<Map> sample(bool deliver, {bool warmup = false}) async {
      final traces = List.generate(count, (_) => EventTrace(scene, pointer += 2, pointer * 750, calls, device: 100000));
      // 只在首次真实预热前连接，空驱动与所有重采都保留同一个鼠标设备。
      if (connected && deliver) {
        if (disconnect == null) binding.handlePointerEvent(traces.first.add!);
        disconnect = traces.last.remove;
      }
      final results = List.generate(count, (_) => EventCalls());
      final send = deliver ? binding.handlePointerEvent : (PointerEvent _) {};
      if (!warmup) await probe.request('begin');
      FakeAsync(includeTimerStackTrace: false).run((clock) {
        for (var i = 0; i < count; i++) {
          final t = traces[i];
          if (!connected && t.add != null) send(t.add!);
          for (final event in t.start) {
            send(event);
          }
          if (t.gap != null) clock.elapse(t.gap!);
          if (t.afterGap != null) send(t.afterGap!);
          if (t.secondDown != null) {
            clock.elapse(const Duration(milliseconds: 80));
            send(t.secondDown!);
            clock.elapse(const Duration(milliseconds: 16));
          }
          final before = calls.updates;
          for (final event in t.updates) {
            send(event);
          }
          final updates = calls.updates - before;
          for (final event in t.end) {
            send(event);
          }
          clock.flushMicrotasks();
          final taps = calls.taps, special = calls.special;
          if (!connected && t.remove != null) send(t.remove!);
          clock.elapse(const Duration(milliseconds: 600));
          if (updates != (deliver ? t.updates.length * scene.listeners : 0) ||
              taps != calls.taps ||
              special != calls.special) {
            throw StateError('$scene 更新次数错误或延迟补发');
          }
          _save(results[i]);
        }
      });
      final result = warmup ? const {} : jsonDecode(await probe.request('end')) as Map;
      if (deliver) {
        if (!warmup && scene.depth == 100) {
          final c = results.single;
          result['calls'] = [c.starts, c.updates, c.ends, c.dx, c.dy];
        }
        for (var i = 0; i < count; i++) {
          results[i].verifyAndReset(scene, engine, listener ? traces[i] : null);
        }
      }
      return result;
    }

    try {
      await sample(false, warmup: true);
      for (var i = 0; i < 4; i++) {
        await sample(true, warmup: true);
      }
      // 首次 VM 服务请求也有懒分配。预热探针，之后每组都记录空驱动。
      await sample(false);
      final rejected = <List<int>>[];
      for (var attempt = 0; attempt < 3; attempt++) {
        final control = await sample(false), active = await sample(true);
        if ([control, active].any((r) => r['gc'] != 0 || r['beforeGC'] == 0 || r['afterGC'] == 0)) {
          rejected.add([
            for (final row in [control, active]) ...[row['beforeGC'], row['gc'], row['afterGC']],
          ]);
          continue;
        }
        return {
          'mode': engine ? 'engine' : 'flutter',
          'baseline': listener ? 'listener' : 'gesture',
          'scene': name,
          'count': count,
          'retries': attempt,
          'rejected': rejected,
          'control': control,
          'active': active,
        };
      }
      throw StateError('$scene 采样期间发生 GC 或未确认回收: $rejected');
    } finally {
      if (disconnect case final remove?) binding.handlePointerEvent(remove);
    }
  }

  /// 只复制标量；解析、构造断言和核验每次回调都在采样窗口之外。
  void _save(EventCalls out) {
    out.starts = calls.starts;
    out.updates = calls.updates;
    out.ends = calls.ends;
    out.taps = calls.taps;
    out.special = calls.special;
    out.replies = calls.replies;
    out.dx = calls.dx;
    out.dy = calls.dy;
    out.scale = calls.scale;
    out.angle = calls.angle;
    out.angleSum = calls.angleSum;
    calls.starts = calls.updates = calls.ends = calls.taps = calls.special = calls.replies = 0;
    calls.dx = calls.dy = calls.scale = calls.angle = calls.angleSum = 0;
  }
}

class _Probe {
  _Probe(this.child) : lines = StreamIterator(child.stdout.transform(utf8.decoder).transform(const LineSplitter()));

  final Process child;
  final StreamIterator<String> lines;

  static Future<_Probe> open() async {
    final uri = (await Service.getInfo()).serverUri;
    if (uri == null || InternetAddress.tryParse(uri.host)?.isLoopback != true) throw StateError('需本机 VM Service');
    final env = Platform.environment;
    final dart = "${env['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/dart.exe";
    final child = await Process.start(dart, [env['EVENT_OBSERVER']!]);
    final probe = _Probe(child);
    unawaited(child.stderr.drain<void>());
    try {
      await probe.request(jsonEncode({'uri': uri.toString(), 'id': Service.getIsolateId(Isolate.current), 'min': 1}));
      return probe;
    } catch (_) {
      await probe.close();
      rethrow;
    }
  }

  Future<String> request(String command) async {
    child.stdin.writeln(command);
    if (!await lines.moveNext().timeout(const Duration(seconds: 4))) throw StateError('VM 采样器已退出');
    if (command != 'end' && lines.current != 'ready') throw StateError('VM 采样器未就绪');
    return lines.current;
  }

  Future<void> close() async {
    await child.stdin.close();
    await lines.cancel();
    if (await child.exitCode.timeout(const Duration(seconds: 3)) != 0) throw StateError('VM 采样器失败');
  }
}
