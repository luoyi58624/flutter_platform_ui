import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/widgets.dart';

import '../../../../../../core_widgets/test/testing.dart' show EmptyWidget;
import 'cases.dart';

/// 独立 Windows Profile 进程；不向测试应用或组件库安装计时器。
Future<void> main() async {
  if (!kProfileMode) throw StateError('必须使用原生 Profile AOT');
  final env = Platform.environment;
  final file = File(env['PROBE_LOG']!);
  final scene = MountCase.values.byName(env['MOUNT_PAIR'] ?? 'size');
  final mode = env['MOUNT_MODE'] ?? 'shared';
  final n = int.parse(env['MOUNT_N'] ?? '100');
  final rounds = int.parse(env['MOUNT_ROUNDS'] ?? '50');
  final skip = int.parse(env['MOUNT_SETTLE'] ?? '5');
  final reversed = env['MOUNT_ORDER'] == 'reverse';
  final arms = (env['MOUNT_ARMS'] ?? 'control,flutter,div').split(',');
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final view = binding.platformDispatcher.implicitView!;
  final body = ValueNotifier<Widget>(EmptyWidget.instance);
  final key = GlobalKey();
  final timings = <int, FrameTiming>{};
  final frames = <int, Map<String, Object>>{};
  final shared = <String, Widget>{};
  final scroll = ScrollController();
  final output = <Map<String, Object?>>[];
  var pointer = 0;
  Never fail(Object error) {
    file.writeAsStringSync(jsonEncode({'error': error.toString()}));
    exit(1);
  }

  FlutterError.onError = (details) => fail(details.exception);
  binding.platformDispatcher.onError = (error, stack) => fail('$error\n$stack');
  binding.addTimingsCallback((batch) {
    for (final item in batch) {
      if (timings.containsKey(item.frameNumber)) fail('帧号重复 ${item.frameNumber}');
      timings[item.frameNumber] = item;
    }
  });
  runApp(
    Directionality(
      textDirection: .ltr,
      child: DefaultTextStyle(
        style: MountCase.textStyle,
        child: MediaQuery.withNoTextScaling(
          child: Align(
            alignment: .topLeft,
            child: ValueListenableBuilder<Widget>(key: key, valueListenable: body, builder: (_, node, _) => node),
          ),
        ),
      ),
    ),
  );
  // 先等引擎给出有效帧号；空壳阶段不创建任何 Div。
  do {
    await binding.endOfFrame;
  } while (binding.platformDispatcher.frameData.frameNumber < 1);

  Future<void> sample(int round, String arm, String phase, VoidCallback action) async {
    var start = -1;
    binding.scheduleFrameCallback((_) {
      start = Timeline.now;
      action();
    });
    await binding.endOfFrame;
    // Windows 上帧开始时读到的还是上一帧编号。等该帧提交后读取，并用引擎时钟交叉校验。
    final id = binding.platformDispatcher.frameData.frameNumber;
    if (id < 0 || frames.containsKey(id)) fail('采样帧号无效 $id');
    frames[id] = {'round': round, 'arm': arm, 'phase': phase, 'start': start};
  }

  for (var i = -skip; i < rounds; i++) {
    for (final arm in i.isOdd != reversed ? arms.reversed : arms) {
      body.value = EmptyWidget.instance;
      await binding.endOfFrame;
      if (key.currentContext!.findRenderObject() is! RenderBox || key.currentContext!.size != .zero) {
        fail('上一批没有卸载');
      }
      Widget create() => scene.batch(arm, mode, n, scroll: scroll);
      await sample(i, arm, 'mount', () {
        body.value = mode == 'shared' && scene != .list ? shared.putIfAbsent(arm, create) : create();
      });
      if (scene == .list && arm != 'control') {
        await sample(i, arm, 'scroll', () => scroll.jumpTo(320));
        final id = ++pointer;
        await sample(
          i,
          arm,
          'down',
          () => binding.handlePointerEvent(PointerDownEvent(pointer: id, kind: .mouse, position: const .new(20, 16))),
        );
        await sample(
          i,
          arm,
          'up',
          () => binding.handlePointerEvent(PointerUpEvent(pointer: id, kind: .mouse, position: const .new(20, 16))),
        );
      }
    }
  }
  body.value = EmptyWidget.instance;
  await binding.endOfFrame;
  final timeout = Stopwatch()..start();
  while (!timings.containsKey(frames.keys.last) && timeout.elapsedMilliseconds < 2000) {
    await Future<void>.delayed(const .new(milliseconds: 30));
  }
  output.add({
    'fixture': 2,
    'revision': env['MOUNT_REV'],
    'batch': env['MOUNT_BATCH'],
    'pid': pid,
    'pair': int.parse(env['MOUNT_PROCESS'] ?? '0'),
    'reverse': reversed,
    'platform': Platform.operatingSystem,
    'engine': 'profile',
    'case': scene.name,
    'mode': mode,
    'n': n,
    'rounds': rounds,
    'settle': skip,
    'arms': arms,
    'hz': view.display.refreshRate,
    'width': view.physicalSize.width,
    'height': view.physicalSize.height,
    'dpr': view.devicePixelRatio,
    'locale': binding.platformDispatcher.locale.toString(),
    'semantics': binding.semanticsEnabled,
    'unit': 'us',
  });
  for (final entry in frames.entries) {
    final timing = timings[entry.key];
    if (timing == null) fail('缺失帧 ${entry.key}');
    final start = entry.value.remove('start') as int;
    final offset = start - timing.timestampInMicroseconds(.buildStart);
    if (offset < 0 || start > timing.timestampInMicroseconds(.buildFinish)) fail('非计时帧 ${entry.key}');
    output.add({
      ...entry.value,
      'frame': entry.key,
      'offset': offset,
      'ui': timing.buildDuration.inMicroseconds,
      'raster': timing.rasterDuration.inMicroseconds,
    });
  }
  file.writeAsStringSync("${output.map(jsonEncode).join('\n')}\n", flush: true);
  exit(0);
}
