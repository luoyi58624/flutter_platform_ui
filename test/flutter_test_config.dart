import 'dart:async';

import 'support/feedback.dart';

/// 跨包回归按起手根安装可观察的反馈；各包自己的测试不加载此夹具。
Future<void> testExecutable(FutureOr<void> Function() main) async {
  ProbeScope.install();
  await main();
}
