import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

/// 示例测试直接挂载 MainApp，需与应用入口执行相同的初始化。
Future<void> testExecutable(FutureOr<void> Function() main) async {
  setUp(Material2Ui.install);
  tearDown(Material2Ui.uninstall);
  await main();
}
