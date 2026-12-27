import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('桌面示例和示例测试只使用内核过滤后的组件入口', () {
    // 直接读取内核声明，新增 hide 项时同步生效。Text 等合法同名组件不能靠源码字符匹配判断。
    final barrel = File('../core_widgets/lib/flutter_widgets.dart').readAsStringSync();
    final hidden = RegExp(r'\bhide\s+([^;]+);').allMatches(barrel).expand((match) {
      final body = match[1]!.replaceAll(RegExp(r'//[^\n]*'), '');
      return body.split(',').map((name) => name.trim()).where((name) => name.isNotEmpty);
    }).toSet();
    expect(hidden, containsAll(['Text', 'Container', 'ListView']));

    final directives = RegExp(
      r'''^\s*(?:import|export)\s+['"]package:(flutter|core_widgets)/([^'"]+)['"]([^;]*);''',
      multiLine: true,
    );
    final failures = <String>[];
    for (final root in ['example/lib', 'example/test']) {
      for (final file in Directory(root).listSync(recursive: true, followLinks: false).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final code = file.readAsStringSync();
        for (final directive in directives.allMatches(code)) {
          final path = directive[2]!;
          if (directive[1] == 'core_widgets' && !path.startsWith('src/')) continue;
          if (const {'foundation.dart', 'gestures.dart', 'services.dart'}.contains(path)) continue;
          if (path == 'rendering.dart' || path == 'semantics.dart') {
            final show = RegExp(r'^\s*show\s+([\w\s,]+)$').firstMatch(directive[3]!);
            if (show != null && show[1]!.split(',').every((s) => !hidden.contains(s.trim()))) continue;
          }
          failures.add('${file.path}: ${directive[0]!.trim()}');
        }
      }
    }
    expect(failures, isEmpty, reason: '统一从 package:win_example/src/ui.dart 获取控件，不直接引入 Flutter 组件库。');
  });
}
