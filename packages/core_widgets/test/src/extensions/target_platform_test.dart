import 'package:core_widgets/extensions.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('只有 Windows、macOS 和 Linux 使用桌面交互', () {
    expect(
      TargetPlatform.values.where((platform) => platform.isDesktop),
      unorderedEquals(<TargetPlatform>[.windows, .macOS, .linux]),
    );
  });
}
