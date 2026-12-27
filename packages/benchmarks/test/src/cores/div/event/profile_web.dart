import 'dart:convert';
import 'dart:js_interop';

import 'profile_run.dart';

@JS('crossOriginIsolated')
external bool get _isolated;

@JS('eventResult')
external set _result(JSString value);

/// 在实际页面中校准 Dart 的计时器。频率是换算单位，不是浏览器允许的时间精度。
Future<void> main() async {
  try {
    final watch = Stopwatch()..start();
    if (!_isolated || watch.frequency != 1000000) throw StateError('需要隔离上下文和高精度时钟');
    final steps = <int>[];
    var previous = watch.elapsedTicks;
    while (steps.length < 512) {
      final now = watch.elapsedTicks;
      if (now != previous) steps.add(now - previous);
      previous = now;
    }
    steps.sort();
    final resolution = steps[steps.length ~/ 2];
    if (resolution <= 0 || resolution > 10) throw StateError('计时步长不合格：$resolution µs');
    final csv = await EventProfile.run(Uri.base.queryParameters);
    _result = jsonEncode({'step': resolution, 'csv': csv}).toJS;
  } catch (error, stack) {
    _result = jsonEncode({'error': '$error\n$stack'}).toJS;
  }
}
