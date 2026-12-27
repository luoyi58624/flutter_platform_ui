import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/widgets.dart';

import 'fixture.dart';

/// 每个进程只跑一种滚动树；外部交替顺序，避免把同一进程的缓存当作两次独立测量。
Future<void> main() async {
  if (!kProfileMode) throw StateError('请使用 Profile AOT');
  final env = Platform.environment;
  final scene = Scene.values.byName(env['VIRTUAL_SCENE']!);
  final forward = env['VIRTUAL_TRACE'] == 'forward';
  final n = int.parse(env['VIRTUAL_N']!);
  final round = int.parse(env['VIRTUAL_ROUND']!);
  final file = File(env['VIRTUAL_LOG']!);
  final binding = scene.flutter ? WidgetsFlutterBinding.ensureInitialized() : EventEngin.ensureInitialized();
  final view = binding.platformDispatcher.implicitView!;
  final body = ValueNotifier<Widget>(const SizedBox.shrink());
  final timings = <int, FrameTiming>{};
  final samples = <int, Map<String, Object>>{};

  Never fail(Object error) {
    File('$file.err').writeAsStringSync(error.toString(), flush: true);
    stderr.writeln(error);
    exit(1);
  }

  FlutterError.onError = (e) => fail(e.toString());
  binding.platformDispatcher.onError = (e, stack) => fail('$e\n$stack');
  binding.addTimingsCallback((batch) {
    for (final t in batch) {
      if (timings.containsKey(t.frameNumber)) fail('重复帧 ${t.frameNumber}');
      timings[t.frameNumber] = t;
    }
  });
  final app = Directionality(
    textDirection: .ltr,
    child: MediaQuery.withNoTextScaling(
      child: Align(
        alignment: .topLeft,
        child: ValueListenableBuilder<Widget>(valueListenable: body, builder: (_, tree, _) => tree),
      ),
    ),
  );
  runApp(scene.flutter ? app : EventEngin.root(child: app));
  do {
    await binding.endOfFrame;
  } while (binding.platformDispatcher.frameData.frameNumber < 1);
  if (view.physicalSize.width < 400 * view.devicePixelRatio || view.physicalSize.height < 600 * view.devicePixelRatio) {
    fail('视口不足 400×600');
  }

  if (EventEngin.ownsView(view.viewId) == scene.flutter) fail('输入入口不符');

  final run = ScrollCase(scene, n);
  body.value = run.tree();
  await binding.endOfFrame;
  final approach = Swipe(1, view.viewId);
  binding.handlePointerEvent(approach.down);
  for (final dy in approach.leadIn) {
    binding.handlePointerEvent(approach.move(dy));
    await binding.endOfFrame;
  }
  binding.handlePointerEvent(approach.up);
  if (run.viewport != 600 || run.offset != Swipe.origin) {
    fail('$scene $n 视口或初始位置不符：${run.offset}');
  }
  var swipe = Swipe(2, view.viewId);
  binding.handlePointerEvent(swipe.down);
  var expected = Swipe.origin;
  var step = 0;
  for (final dy in swipe.moves(forward: forward)) {
    if (forward && step >= Swipe.warm && (step - Swipe.warm) % 8 == 0) {
      binding.handlePointerEvent(swipe.up);
      swipe = Swipe(swipe.pointer + 1, view.viewId);
      binding.handlePointerEvent(swipe.down);
    }
    step++;
    final event = swipe.move(dy);
    expected -= dy;
    run.reset();
    var start = -1, input = -1;
    binding.scheduleFrameCallback((_) {
      start = Timeline.now;
      binding.handlePointerEvent(event);
      input = Timeline.now - start;
    });
    await binding.endOfFrame;
    if ((run.offset - expected).abs() > 0.01) {
      fail('$scene $n 第 $step 帧：期望 $expected，实际 ${run.offset}');
    }
    if (step <= Swipe.warm) continue;
    final id = binding.platformDispatcher.frameData.frameNumber;
    if (samples.containsKey(id) || start < 0) fail('无效帧 $id');
    samples[id] = {
      'dy': dy,
      'start': start,
      'pixels': run.offset,
      'dispatch': input,
      'builds': run.builds,
      'layouts': run.layouts,
      'mounts': run.mounts,
      'live': run.live,
      'types': run.types,
      'slots': run.slots,
      'layout': run.layoutUs,
      'paint': run.paintUs,
    };
  }
  binding.handlePointerEvent(swipe.up);
  body.value = const SizedBox.shrink();
  await binding.endOfFrame;
  if (run.live != 0 || run.attached) fail('卸载后残留 ${run.live}');
  run.dispose();

  final wait = Stopwatch()..start();
  while (!timings.containsKey(samples.keys.last) && wait.elapsedMilliseconds < 2000) {
    await Future<void>.delayed(const .new(milliseconds: 25));
  }
  for (final entry in samples.entries) {
    final t = timings[entry.key] ?? fail('缺帧 ${entry.key}');
    final frame = entry.value;
    final start = frame.remove('start') as int;
    final offset = start - t.timestampInMicroseconds(.buildStart);
    if (offset < 0 || start > t.timestampInMicroseconds(.buildFinish)) fail('帧号错配 ${entry.key}');
    frame.addAll({
      'id': entry.key,
      'offset': offset,
      'ui': t.buildDuration.inMicroseconds,
      'raster': t.rasterDuration.inMicroseconds,
    });
  }
  file.writeAsStringSync(
    jsonEncode({
      'suite': 2,
      'commit': env['VIRTUAL_REV'],
      'sdk': env['VIRTUAL_SDK'],
      'device': env['VIRTUAL_DEVICE'],
      'os': Platform.operatingSystemVersion,
      'mode': 'profile',
      'pid': pid,
      'round': round,
      'trace': forward ? 'forward' : 'roundtrip',
      'scene': scene.name,
      'n': n,
      'order': round.isEven ? 'normal' : 'reverse',
      'dpr': view.devicePixelRatio,
      'hz': view.display.refreshRate,
      'semantics': binding.semanticsEnabled,
      'unit': 'us',
      'frames': samples.values.toList(),
    }),
    flush: true,
  );
  exit(0);
}
