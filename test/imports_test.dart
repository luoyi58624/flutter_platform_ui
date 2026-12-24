import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _sources(String path) =>
    Directory(path)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

void main() {
  test('核心和无样式组件整库转导的入口都通过 show 列出公开名称', () {
    final directive = RegExp(r'''^export\s+['"][^'"]+['"]\s+show\s+\w+(?:\s*,\s*\w+)*$''');
    // 上层已用 show 限定名称的库允许同时包含实现，其余入口必须自行限定导出。
    void check(String entry, List<String> requiredModules) {
      final file = File(entry);
      final modules = RegExp(r"export '([\w/]+)/index\.dart';")
          .allMatches(file.readAsStringSync())
          .map((match) => match[1]!);
      expect(modules.map((path) => path.split('/').last), containsAll(requiredModules));
      for (final module in modules) {
        final index = File('${file.parent.path}/$module/index.dart');
        final source = index.readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
        final statements = source.split(';').map((s) => s.trim()).where((s) => s.isNotEmpty && s != 'library');
        expect(statements, isNotEmpty, reason: index.path);
        expect(statements, everyElement(matches(directive)), reason: index.path);
      }
    }

    check('lib/src/cores/index.dart', ['div', 'editable', 'form', 'menu', 'popup', 'scroll', 'selection']);
    check('lib/base_widgets.dart', ['checkbox', 'drawer', 'input', 'radio', 'slider', 'table', 'tag', 'tree']);
  });

  test('核心不得反向依赖或转导无样式组件，两个入口可以同时导入', () {
    final dependency = RegExp(
      r'''^\s*(?:import|export|part)\s+['"](?:[^'"]*/)?base_widgets(?:\.dart|/)''',
      multiLine: true,
    );
    for (final file in _sources('lib')) {
      final path = file.path.replaceAll('\\', '/');
      if (path == 'lib/base_widgets.dart' || path.startsWith('lib/src/base_widgets/')) continue;
      expect(file.readAsStringSync(), isNot(matches(dependency)), reason: path);
    }
    final widgets = File('lib/base_widgets.dart').readAsStringSync();
    final exports = RegExp(r"^export '([^']+)'", multiLine: true).allMatches(widgets).map((m) => m[1]!);
    expect(exports, everyElement(startsWith('src/base_widgets/')));
    expect(exports, contains('src/base_widgets/button_group/button_group.dart'));
    for (final name in ['Checkbox', 'Dialog', 'Input', 'Radio', 'Switch', 'Tabs', 'Table', 'Tree']) {
      final module = name.toLowerCase();
      expect(exports.any((path) => path.endsWith('/$module.dart') || path.contains('/$module/')), isTrue, reason: name);
    }
    final cores = File('lib/src/cores/index.dart').readAsStringSync();
    expect(cores, contains("export 'base/button.dart' show Button;"));
    expect(cores, contains("export 'base/card.dart' show Card;"));
    expect(cores, contains('show Scaffold,'));
    expect(cores, contains('show Progress,'));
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
