import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart' show kReleaseMode;

import 'frames.dart';

@JS('crossOriginIsolated')
external bool get _isolated;

@JS('performance.now')
external double _now();

@JS('mountResult')
external set _result(JSString value);

/// 一个隔离的 Chrome 进程只跑一个版本、场景与声明方式。页面返回原始帧，不做筛选。
Future<void> main() async {
  try {
    if (!kReleaseMode || !_isolated) throw StateError('需要 Release 和跨源隔离');
    final env = Uri.base.queryParameters;
    _result = (await captureFrames(
      env,
      platform: 'web',
      pid: int.parse(env['MOUNT_PROCESS_ID']!),
      // dart2js 下 Timeline.now 与引擎不是同一种时钟。
      clock: () => (_now() * 1000).toInt(),
      fail: (error) {
        _result = jsonEncode({'error': error.toString()}).toJS;
        throw error;
      },
    )).toJS;
  } catch (error, stack) {
    _result = jsonEncode({'error': '$error\n$stack'}).toJS;
  }
}
