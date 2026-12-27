import 'dart:async';
import 'dart:io';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'workload.dart';

/// 逐笔采样独立于吞吐回放。一个进程只装一种生产 binding，不使用虚拟时钟。
Future<void> main() async {
  final env = Platform.environment;
  final path = env['EVENT_OUTPUT'];
  if (path == null || path.isEmpty) exit(64);
  final output = File(path);
  try {
    output.createSync(exclusive: true);
  } on FileSystemException {
    exit(73);
  }
  try {
    if (!kProfileMode) throw StateError('请以 --profile 编译');
    final mode = env['EVENT_MODE'], baseline = env['EVENT_BASELINE'] ?? 'listener';
    if (mode != 'engine' && mode != 'flutter') throw ArgumentError('EVENT_MODE=engine 或 flutter');
    if (baseline != 'listener' && baseline != 'gesture') throw ArgumentError('EVENT_BASELINE=listener 或 gesture');
    final batches = int.parse(env['EVENT_BATCHES'] ?? '1');
    final shortBatches = int.parse(env['EVENT_SHORT_BATCHES'] ?? '$batches');
    final warmup = int.parse(env['EVENT_WARMUP'] ?? '1');
    final cases = env['EVENT_CASES']?.split(',') ?? [...EventScene.values.map((e) => e.name), 'mouseConnected'];
    if (warmup < 1 || batches < 1 || shortBatches < 1 || cases.toSet().length != cases.length) {
      throw ArgumentError('请检查预热、批次及场景');
    }
    final binding = mode == 'engine' ? EventEngin.ensureInitialized() : WidgetsFlutterBinding.ensureInitialized();
    final probe = _Probe(binding, mode == 'engine', baseline == 'listener');
    output.writeAsStringSync(await probe.run(cases, batches, shortBatches, warmup), flush: true);
  } catch (error, stack) {
    output.writeAsStringSync('ERROR: $error\n$stack', flush: true);
    exit(1);
  }
  exit(0);
}

/// Stopwatch 的绝对 ticks 只在本进程内相减，不能与合成输入时间戳或 FrameTiming 的微秒混算。
class _Sample {
  _Sample(this.scene, this.batch, this.step, this.phase, {this.connected = false});

  final EventScene scene;
  final bool connected;
  final int batch, step;
  final String phase;
  int count = 0, frame = -1;
  int? down;
  late int send, first, last, returned, paint;
}

class _Probe extends EventCalls {
  _Probe(this.binding, this.engine, this.listener);

  final WidgetsBinding binding;
  final bool engine, listener;
  final watch = Stopwatch()..start();
  final pulse = ValueNotifier(0);
  final _samples = <_Sample>[];
  final _timings = <int, FrameTiming>{};
  _Sample? _active, pendingPaint;
  PointerRemovedEvent? _disconnect;
  Completer<void>? _held;
  String? _failure;
  int _sequence = 0;

  /// 每层回调都读同一时钟，首末回调的差值包含中间各层派发。
  void _hit() {
    final s = _active;
    if (s == null) return;
    s.last = watch.elapsedTicks;
    if (s.count++ == 0) {
      s.first = s.last;
      _held?.complete();
    }
  }

  @override
  void tap() {
    _hit();
    super.tap();
  }

  @override
  void other() {
    _hit();
    super.other();
  }

  @override
  void end(Object input) {
    // tapPhases 的 TapUp 和 Tap 都在抬手阶段，只取最终业务点击。
    if (listener || _active?.scene == EventScene.cancel) _hit();
    super.end(input);
  }

  @override
  void move(Offset delta) {
    _hit();
    super.move(delta);
  }

  @override
  void zoom(double value) {
    _hit();
    super.zoom(value);
  }

  @override
  void rotate(double radians, double factor) {
    _hit();
    super.rotate(radians, factor);
  }

  Future<String> run(List<String> cases, int batches, int shortBatches, int warmup) async {
    final view = binding.platformDispatcher.implicitView!;
    final hz = view.display.refreshRate, dpr = view.devicePixelRatio;
    FlutterError.onError = (error) => _failure ??= error.toString();
    void receive(List<FrameTiming> frames) {
      for (final timing in frames) {
        _timings[timing.frameNumber] = timing;
      }
    }

    binding.addTimingsCallback(receive);
    try {
      for (final name in cases) {
        final connected = name == 'mouseConnected';
        final scene = connected ? EventScene.mouseTap : EventScene.values.byName(name);
        runApp(
          CustomPaint(
            foregroundPainter: _Marker(this),
            child: scene.target(this, div: engine, listener: listener),
          ),
        );
        await binding.endOfFrame.timeout(const Duration(seconds: 5));
        await Future<void>.delayed(Duration.zero);
        if (EventEngin.ownsView(view.viewId) != engine) throw StateError('输入域错误');
        if (listener || scene.rawPointer || scene == .tap10) {
          final hit = HitTestResult();
          binding.hitTestInView(hit, EventTrace.point, view.viewId);
          scene.verifyPath(hit.path, engine);
        }
        final count = scene.continuous ? batches : shortBatches;
        try {
          for (var batch = -warmup; batch < count; batch++) {
            await _trace(scene, batch, connected);
          }
        } finally {
          if (_disconnect case final remove?) binding.handlePointerEvent(remove);
          _disconnect = null;
        }
      }
      // 引擎分批上报，不能把最先抵达的计时按数组下标硬配给输入。
      await _drain().timeout(const Duration(seconds: 5));
      if (_failure != null) throw StateError(_failure!);
      if (hz != view.display.refreshRate || dpr != view.devicePixelRatio) throw StateError('显示配置变化');
      final csv = StringBuffer(
        'mode,baseline,scene,batch,step,phase,count,frequency,send,first,last,returned,paint,frame,vsync,build,raster,totalSpan,hz,dpr,origin\n',
      );
      for (final s in _samples) {
        final t = _timings[s.frame];
        if (t == null) throw StateError('帧 ${s.frame} 缺少计时');
        csv.writeln(
          [
            engine ? 'engine' : 'flutter',
            listener ? 'listener' : 'gesture',
            s.connected ? 'mouseConnected' : s.scene.name,
            s.batch,
            s.step,
            s.phase,
            s.count,
            watch.frequency,
            s.send,
            s.first,
            s.last,
            s.returned,
            s.paint,
            s.frame,
            t.timestampInMicroseconds(FramePhase.vsyncStart),
            t.buildDuration.inMicroseconds,
            t.rasterDuration.inMicroseconds,
            t.totalSpan.inMicroseconds,
            hz,
            dpr,
            s.down ?? s.send,
          ].join(','),
        );
      }
      return csv.toString();
    } finally {
      binding.removeTimingsCallback(receive);
      pulse.dispose();
    }
  }

  Future<void> _drain() async {
    while (!_timings.containsKey(_samples.last.frame)) {
      pulse.value++;
      await binding.endOfFrame;
    }
  }

  Future<void> _trace(EventScene scene, int batch, bool connected) async {
    final id = ++_sequence;
    final trace = EventTrace(scene, 1000000 + id * 2, id * 1500, this, device: 100000);
    final send = binding.handlePointerEvent;
    // 常驻设备在第一次真实预热时加入，整个场景结束后才移除。
    if (trace.add != null && _disconnect == null) send(trace.add!);
    if (connected) _disconnect = trace.remove;
    if (scene == EventScene.longPress && !listener) {
      // 等真实的 500ms 定时器回调及其绘制完成，再放开指针。
      await _measure(_Sample(scene, batch, 0, 'timeout'), trace.start.single);
      send(trace.end.single);
    } else {
      final down = watch.elapsedTicks;
      trace.start.forEach(send);
      if (trace.gap != null) await Future<void>.delayed(trace.gap!);
      // 移出取消与原始 Move 对齐；Up 只负责收尾，不能拿来触发第二次计时。
      if (scene == .tapExit) {
        await _measure(_Sample(scene, batch, 0, 'exit')..down = down, trace.afterGap!);
      } else if (trace.afterGap != null) {
        send(trace.afterGap!);
      }
      if (trace.secondDown != null) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        send(trace.secondDown!);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (scene.continuous) {
        for (var i = 0; i < EventTrace.moves; i++) {
          await _measure(_Sample(scene, batch, i, 'update'), trace.updates[i]);
        }
        trace.end.forEach(send);
      } else if (scene == .tapExit) {
        send(trace.end.single);
      } else {
        await _measure(
          _Sample(scene, batch, 0, scene == .cancel ? 'cancel' : 'up', connected: connected)..down = down,
          trace.end.single,
        );
      }
    }
    if (!connected && trace.remove != null) send(trace.remove!);
    verifyAndReset(scene, engine, listener ? trace : null);
  }

  /// 稳态笔在帧开头投送，业务返回后才通知画笔；长按则在定时器到达后请求绘制。
  Future<void> _measure(_Sample s, PointerEvent event) async {
    void dispatch() {
      _active = s;
      s.send = watch.elapsedTicks;
      binding.handlePointerEvent(event);
      s.returned = watch.elapsedTicks;
    }

    void redraw() {
      pendingPaint = s;
      pulse.value++;
    }

    final timeout = s.phase == 'timeout';
    if (timeout) {
      _held = Completer<void>();
      dispatch();
      await _held!.future.timeout(const Duration(seconds: 3));
      _held = null;
      redraw();
    } else {
      binding.scheduleFrameCallback((_) {
        dispatch();
        redraw();
      });
    }
    await binding.endOfFrame.timeout(const Duration(seconds: 3));
    _active = null;
    if (_failure != null) throw StateError(_failure!);
    final expected = s.scene == .tap10 && !listener ? 1 : s.scene.listeners;
    if (s.count != expected ||
        s.frame < 0 ||
        s.paint < s.last ||
        s.paint < s.returned ||
        !timeout && s.last > s.returned ||
        _samples.isNotEmpty && _samples.last.frame >= s.frame) {
      throw StateError('${s.scene.name} ${s.batch}:${s.step} 回调 ${s.count} 次，绘制帧 ${s.frame}');
    }
    if (s.batch >= 0) _samples.add(s);
  }
}

/// 透明命中的共同绘制负载。只在真正执行 paint 时读取引擎帧号。
class _Marker extends CustomPainter {
  _Marker(this.probe) : super(repaint: probe.pulse);
  final _Probe probe;
  final _brush = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final s = probe.pendingPaint;
    if (s != null) {
      s.paint = probe.watch.elapsedTicks;
      s.frame = probe.binding.platformDispatcher.frameData.frameNumber;
      probe.pendingPaint = null;
    }
    _brush.color = probe.pulse.value.isEven ? const Color(0xff225588) : const Color(0xff558822);
    canvas.drawRect(const Rect.fromLTWH(4, 4, 10, 10), _brush);
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Marker oldDelegate) => true;
}
