import 'dart:io';

import 'profile_run.dart';

/// 同一份 AOT 产物分进程启动，每个进程只安装一种生产 binding。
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
    output.writeAsStringSync(await EventProfile.run(env), flush: true);
  } catch (error, stack) {
    output.writeAsStringSync('ERROR: $error\n$stack', flush: true);
    exit(1);
  }
  exit(0);
}
