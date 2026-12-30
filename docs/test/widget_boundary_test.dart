import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // 在文档工程检查各组件包的边界，不让内核反向依赖品牌库。
  final root = Directory.current.parent;
  const folders = [
    'packages/core_widgets/lib',
    'packages/ios_ui/lib',
    'packages/material2_ui/lib',
    'packages/material2_ui/example/lib',
    'packages/material2_ui/example/test',
    'packages/win_ui/lib',
    'packages/win_ui/example/lib',
    'packages/win_ui/example/test',
    'packages/benchmarks/lib',
    'example/lib',
    'example/test',
    'docs/lib',
  ];
  late final sources = {
    for (final folder in folders)
      for (final file in Directory.fromUri(
        root.uri.resolve(folder),
      ).listSync(recursive: true, followLinks: false).whereType<File>())
        if (file.path.endsWith('.dart'))
          file.uri.path.substring(root.uri.path.length): file
              .readAsStringSync(),
  };

  test('组件和示例只使用过滤后的 Widget；品牌库仅借用图标与本地化资源', () {
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]package:(flutter/(?:widgets|material|cupertino)\.dart|flutter/src/(?:widgets|material|cupertino)/[^'"]+|material_ui/[^'"]+)['"]([^;]*);''',
      multiLine: true,
    );
    final shown = RegExp(r'^(?:as \w+ )?show ([\w, ]+)$');
    const resources = {
      'Icons',
      'GlobalMaterialLocalizations',
      'MaterialLocalizations',
    };
    // 按文件限定原件：滚动对照仅需两种原生视口和双方共用的条目内容。
    const measurementWidgets = {
      'packages/benchmarks/lib/particles.dart': {'DecoratedBox'},
      'example/lib/src/pages/scroll_performance.dart': {'ListView'},
      'docs/lib/examples/div/performance.dart': {
        'ColoredBox',
        'DecoratedBox',
        'IgnorePointer',
        'Positioned',
        'Stack',
        'Text',
        'TextStyle',
      },
      'docs/lib/examples/scroll/performance.dart': {
        'DecoratedBox',
        'GridView',
        'ListView',
        'Text',
      },
    };
    final failures = <String>[];
    for (final entry in sources.entries) {
      if (entry.key == 'packages/core_widgets/lib/flutter_widgets.dart') {
        continue;
      }
      for (final match in directive.allMatches(entry.value)) {
        final target = match[1]!;
        final scope = match[2]!.trim().replaceAll(RegExp(r'\s+'), ' ');
        final names = shown
            .firstMatch(scope)?[1]
            ?.split(',')
            .map((name) => name.trim());
        if (target == 'material_ui/material_ui.dart' &&
            names != null &&
            names.every(resources.contains)) {
          continue;
        }
        final allowed = measurementWidgets[entry.key];
        if (allowed != null &&
            target == 'flutter/widgets.dart' &&
            scope.startsWith('as baseline show ') &&
            names != null &&
            names.every(allowed.contains)) {
          continue;
        }
        failures.add('${entry.key}: ${match[0]!.trim()}');
      }
    }
    expect(failures, isEmpty);
  });

  test('正文默认继承宿主；示例和截图不打包、注册或指定字族', () {
    final violations = <String>[];
    final assignments = RegExp(
      r'\b(?:fontFamily(?:Fallback)?\s*:|FontLoader\b|loadFontFromList\b)',
    );
    // 只放行原值传递：同名参数、宿主样式、输入法配置和 IconData。
    // 一旦写入名字或用 ?? 补默认值，下面的检查仍会报出对应文件。
    final forwarded = RegExp(
      r'\b(fontFamily(?:Fallback)?)\s*:\s*(?:(?:config\.)?style\??\.|icon\.)?\1\s*,',
    );
    for (final entry in sources.entries) {
      final path = entry.key;
      var code = entry.value;
      if (path.startsWith('packages/core_widgets/lib/')) {
        // Style 自动生成的 copyWith/merge 处理空值，并不选择字族。
        if (path.endsWith('/styles/style/style.g.dart')) continue;
        code = code.replaceAll(forwarded, '');
      } else if (path.endsWith('/win_ui/lib/src/components/form/text_format/index.dart')) {
        // 富文本只传递调用方在对话框中选定的值。
        code = code.replaceFirst('fontFamily: family,', '');
      }
      if (assignments.hasMatch(code)) violations.add(path);
    }
    for (final member in folders.where((path) => path.endsWith('/lib'))) {
      final spec = File.fromUri(
        root.uri.resolve(member).resolve('pubspec.yaml'),
      );
      if (RegExp(
        r'^\s*fonts\s*:',
        multiLine: true,
      ).hasMatch(spec.readAsStringSync())) {
        violations.add(spec.path);
      }
    }
    expect(violations, isEmpty);
  });
}
