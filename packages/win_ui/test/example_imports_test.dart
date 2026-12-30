import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('控件目录能按公开的 Win 类型定位到相关窗口，包括关联的枚举和结果类型', () {
    final show = RegExp(r'\bshow\s+([^;]+);');
    final name = RegExp(r'\bWin[A-Z]\w+\b');
    final exported = <String>{};
    for (final path in ['lib/win_ui.dart', 'lib/src/components/index.dart', 'lib/src/menus/index.dart']) {
      final source = File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
      for (final list in show.allMatches(source)) {
        exported.addAll(name.allMatches(list[1]!).map((m) => m[0]!));
      }
    }
    final catalog = File('example/lib/src/controls/catalog.dart').readAsStringSync();
    final indexed = RegExp(r"'(Win[A-Z]\w+)'").allMatches(catalog).map((m) => m[1]!).toSet();
    expect(indexed, unorderedEquals(exported));
  });

  test('桌面示例、示例测试和 Windows 文档预览只使用内核过滤后的组件入口', () {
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
    const docs = '../../docs/lib/examples/win_ui';
    // 独立使用 packages/ 时不要求同时检出文档站。
    for (final root in ['example/lib', 'example/test', if (Directory('../../docs/lib/examples').existsSync()) docs]) {
      for (final file in Directory(root).listSync(recursive: true, followLinks: false).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final code = file.readAsStringSync();
        for (final directive in directives.allMatches(code)) {
          final path = directive[2]!;
          if (directive[1] == 'core_widgets' && !path.startsWith('src/')) continue;
          // 文档索引从示例本身读取 @Preview；只允许导入这个注解，不开放其他 Flutter 组件。
          if (root == docs &&
              path == 'widget_previews.dart' &&
              directive[0]!.trimLeft().startsWith('import') &&
              directive[3]!.trim() == 'show Preview' &&
              code.contains('@Preview(')) {
            continue;
          }
          if (const {'foundation.dart', 'gestures.dart', 'services.dart'}.contains(path)) continue;
          if (path == 'rendering.dart' || path == 'semantics.dart') {
            final show = RegExp(r'^\s*show\s+([\w\s,]+)$').firstMatch(directive[3]!);
            if (show != null && show[1]!.split(',').every((s) => !hidden.contains(s.trim()))) continue;
          }
          failures.add('${file.path}: ${directive[0]!.trim()}');
        }
      }
    }
    expect(failures, isEmpty, reason: '桌面示例使用 win_example 的 ui.dart，文档预览使用 core_widgets 过滤入口，不直接引入 Flutter 组件库。');
  });
}
