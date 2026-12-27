import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Timeline;
import 'dart:io';

import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/widgets.dart';

import 'cases.dart';
import 'frames.dart';

/// 独立 Windows Profile 进程；不向测试应用或组件库安装计时器。
Future<void> main() => runProfile();

/// 手工渲染使用独立入口注入场景，旧版本的同路径对照不依赖新的渲染接口。
Future<void> runProfile({Widget Function(MountCase scene, int count)? manual}) async {
  if (!kProfileMode) throw StateError('必须使用原生 Profile AOT');
  final env = Platform.environment;
  final file = File(env['PROBE_LOG']!);
  final data = await captureFrames(
    env,
    platform: Platform.operatingSystem,
    pid: pid,
    clock: () => Timeline.now,
    manual: manual,
    fail: (error) {
      file.writeAsStringSync(jsonEncode({'error': error.toString()}));
      exit(1);
    },
  );
  file.writeAsStringSync(data, flush: true);
  exit(0);
}
