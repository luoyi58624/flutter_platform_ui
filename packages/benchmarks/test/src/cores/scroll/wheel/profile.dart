import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/widgets.dart';

import 'fixture.dart';

/// 由 virtual/record.ps1 在非输入桌面启动。每个进程只测一种内容，保留逐帧位移供跨版本核对。
Future<void> main() async {
  final env = Platform.environment;
  final output = File(env['VIRTUAL_LOG']!);
  Never fail(Object error) {
    File('${output.path}.err').writeAsStringSync(error.toString(), flush: true);
    exit(1);
  }

  if (!kProfileMode || env['VIRTUAL_N'] != '${WheelCase.count}') fail('只支持 Profile 和 1000 行');
  final binding = EventEngin.ensureInitialized();
  final dispatcher = binding.platformDispatcher;
  final view = dispatcher.implicitView!;
  FlutterError.onError = (details) => fail(details);
  dispatcher.onError = (error, stack) => fail('$error\n$stack');
  final run = WheelCase(env['VIRTUAL_SCENE']!, view.viewId);
  final timings = <int, FrameTiming>{};
  binding.addTimingsCallback((batch) {
    for (final t in batch) {
      timings[t.frameNumber] = t;
    }
  });
  runApp(EventEngin.root(child: run.tree()));
  do {
    await binding.endOfFrame;
  } while (dispatcher.frameData.frameNumber < 1);
  if (!EventEngin.ownsView(view.viewId) ||
      view.physicalSize.width / view.devicePixelRatio < 640 ||
      view.physicalSize.height / view.devicePixelRatio < 512) {
    fail('输入入口或窗口尺寸不符');
  }

  // 只固定传给动画的时间步长，不替换引擎帧、渲染管线或真实计时。包含 MouseTracker 的帧尾另计。
  final begin = dispatcher.onBeginFrame!;
  var clock = binding.currentSystemFrameTimeStamp;
  var start = 0, postStart = 0, postUs = 0;
  dispatcher.onBeginFrame = (_) {
    clock += WheelCase.step;
    start = Timeline.now;
    begin(clock);
  };
  // RendererBinding 在自己的 persistent callback 最后登记 MouseTracker，
  // 在它之后排队结束计时。窗内含同期其他帧尾回调，不等同于单个函数自耗时。
  binding.addPersistentFrameCallback((_) {
    binding.addPostFrameCallback((_) => postUs = Timeline.now - postStart);
  });
  binding.handlePointerEvent(run.add);
  await binding.endOfFrame;
  final samples = <Map<String, num>>[];
  for (final warm in [true, false]) {
    final frames = warm ? 24 : WheelCase.frames;
    for (var i = 0; i < frames; i++) {
      if (i % WheelCase.spacing == 0 && i < WheelCase.pulses * WheelCase.spacing) {
        binding.handlePointerEvent(run.wheel(i));
      }
      binding.addPostFrameCallback((_) => postStart = Timeline.now);
      await binding.endOfFrame;
      if (warm) continue;
      samples.add({
        'id': dispatcher.frameData.frameNumber,
        'pixels': run.position.pixels,
        'start': start,
        'postFrame': postUs,
      });
    }
    if (warm) {
      run.position.jumpTo(0);
      await binding.endOfFrame;
      await binding.endOfFrame;
    }
  }
  if (run.position.pixels != WheelCase.target) fail('异常终点：${run.position.pixels}');
  binding.handlePointerEvent(run.remove);
  runApp(const SizedBox.shrink());
  await binding.endOfFrame;
  run.dispose();
  final wait = Stopwatch()..start();
  while (!timings.containsKey(samples.last['id']) && wait.elapsedMilliseconds < 2000) {
    await Future<void>.delayed(const .new(milliseconds: 25));
  }
  for (final sample in samples) {
    final t = timings[sample['id']] ?? fail('缺帧 $sample');
    final at = sample.remove('start')!;
    if (at < t.timestampInMicroseconds(.buildStart) || at > t.timestampInMicroseconds(.buildFinish)) {
      fail('帧号不匹配 $sample');
    }
    sample['ui'] = t.buildDuration.inMicroseconds;
    sample['raster'] = t.rasterDuration.inMicroseconds;
  }
  output.writeAsStringSync(
    jsonEncode({
      'commit': env['VIRTUAL_REV'],
      'sdk': env['VIRTUAL_SDK'],
      'os': Platform.operatingSystemVersion,
      'device': env['VIRTUAL_DEVICE'],
      'dpr': view.devicePixelRatio,
      'hz': view.display.refreshRate,
      'semantics': binding.semanticsEnabled,
      'round': int.parse(env['VIRTUAL_ROUND']!),
      'scene': run.scene,
      'unit': 'us',
      'frames': samples,
    }),
    flush: true,
  );
  exit(0);
}
