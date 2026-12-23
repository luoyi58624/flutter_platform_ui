import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _sources(String path) =>
    Directory(path)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

void main() {
  test('核心组件整库转导的入口只通过 show 列出公开名称，不依赖命名前缀', () {
    final directive = RegExp(r'''^export\s+['"][^'"]+['"]\s+show\s+\w+(?:\s*,\s*\w+)*$''');
    final cores = File('lib/src/cores/index.dart').readAsStringSync();
    // 上层已用 show 限定名称的库允许同时包含实现，其余入口必须自行限定导出。
    final modules = RegExp(r"export '([a-z_]+)/index\.dart';").allMatches(cores).map((match) => match[1]!);
    expect(modules, containsAll(['div', 'editable', 'form', 'menu', 'popup', 'scroll', 'selection', 'table', 'tree']));
    for (final module in modules) {
      final file = File('lib/src/cores/$module/index.dart');
      final source = file.readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
      final statements = source.split(';').map((s) => s.trim()).where((s) => s.isNotEmpty && s != 'library');
      expect(statements, isNotEmpty, reason: file.path);
      expect(statements, everyElement(matches(directive)), reason: file.path);
    }
  });

  test('Widget 统一走组件入口，原生同名类型须用 as 和 show 显式导入', () {
    final native = RegExp(
      r'''^\s*import\s+['"]package:flutter/widgets\.dart['"]\s+as\s+\w+\s+show\s+\w+(?:\s*,\s*\w+)*\s*;''',
      multiLine: true,
    );
    final direct = RegExp(
      r'''^\s*(import|export)\s+['"]package:flutter/(?:widgets\.dart|material\.dart|cupertino\.dart|src/widgets/)''',
      multiLine: true,
    );
    final violations = <String>[];
    for (final folder in ['lib', 'test', 'example/lib', 'example/test']) {
      for (final file in _sources(folder)) {
        if (file.path.replaceAll('\\', '/') == 'lib/src/official_widgets.dart') continue;
        if (direct.hasMatch(file.readAsStringSync().replaceAll(native, ''))) violations.add(file.path);
      }
    }
    expect(violations, isEmpty);
  });

  test('组件契约不依赖外观包，也不按运行平台选择实现', () {
    for (final file in _sources('lib')) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:platform_ui/')), reason: file.path);
      if (file.path.replaceAll('\\', '/').startsWith('lib/src/components/')) {
        expect(
          source,
          isNot(matches(RegExp(r'defaultTargetPlatform|TargetPlatform\.|Platform\.is'))),
          reason: file.path,
        );
      }
    }
  });
}
