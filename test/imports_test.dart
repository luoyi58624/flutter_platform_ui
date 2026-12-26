import 'dart:io';

import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/cores.dart' as core;
import 'package:core_widgets/event.dart' as event;
import 'package:core_widgets/extensions.dart' as ext;
import 'package:core_widgets/flutter_widgets.dart' as flutter;
import 'package:core_widgets/foundation.dart' as foundation;
import 'package:core_widgets/style.dart' as style;
import 'package:core_widgets/widgets.dart' as widgets;
import 'package:flutter_test/flutter_test.dart';

Iterable<File> _sources(String path) =>
    Directory(path)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

void main() {
  const publicEntries = {
    'core_widgets': {
      'base_widgets.dart',
      'cores.dart',
      'event.dart',
      'extensions.dart',
      'flutter_widgets.dart',
      'foundation.dart',
      'style.dart',
      'widgets.dart',
    },
    'material2_ui': {'material2_ui.dart'},
  };

  const graph = {
    'core_widgets': <String>{},
    'material2_ui': {'core_widgets'},
    'benchmarks': {'core_widgets', 'material2_ui'},
    'example': {'core_widgets'},
    'flutter_platform_ui': {'core_widgets', 'material2_ui'},
  };

  String path(String name) => switch (name) {
    'flutter_platform_ui' => '.',
    'example' => 'example',
    _ => 'packages/$name',
  };

  test('扩展从 extensions 引入，可用于 Flutter 类型和 Style', () {
    expect(ext.AxisExt(flutter.Axis.horizontal).isHorizontal, isTrue);
    expect(ext.AxisDirectionExt(flutter.AxisDirection.left).flipped, flutter.AxisDirection.right);
    expect(ext.BrightnessExt(flutter.Brightness.dark).reverse, flutter.Brightness.light);
    expect(ext.ColorExt.tryParseHex('#123456'), const flutter.Color(0xff123456));
    const offset = flutter.Offset(2, 3);
    expect(ext.SizeExt(ext.OffsetExt(offset).toSize).toOffset, offset);
    const view = style.Style();
    expect(ext.StyleTapExt(view).withTapFade().onTap?.opacity, 0.2);
    expect(ext.StyleLoadingExt(view).withLoading().animation, hasLength(1));
  });

  test('事件入口提供交互声明和详情，Div 直接接收该声明', () {
    void onTap(event.TapEventDetails details) {}
    final input = event.Event(config: const event.EventConfig(), onTap: onTap);
    expect(core.Div(event: input).event, same(input));
    expect(event.StopPropagation(child: core.Div()), isA<core.Div>());
  });

  test('基础组件和内核直接使用所属入口的绑定、快捷键与样式', () {
    expect(const base.Checkbox(), isA<widgets.ModelValue<bool>>());
    const item = core.MenuItem(title: '复制', shortcut: foundation.Shortcut.copy);
    expect(item.shortcut, same(foundation.Shortcut.copy));
    const view = style.Style(opacity: 0.5);
    const progress = core.Progress(color: flutter.Color(0xff123456), style: view);
    expect(progress.style, same(view));
    expect(progress.shape, core.ProgressShape.line);
    expect(progress.motion, core.ProgressMotion.sweep);
  });

  test('基础组件直接从 base_widgets 获取', () {
    expect(base.Button(), isA<core.Div>());
    expect(const base.Card(), isA<core.Div>());
    expect(const base.Input(), isA<widgets.ModelValue<String>>());
    expect(const base.ContextMenu(child: core.Div()).style, isNull);
  });

  test('内核选区预设使用 style 入口的句柄与放大镜', () {
    const style.SelectionHandleBuilder androidHandle = style.buildAndroidHandle;
    const style.SelectionHandleBuilder iosHandle = style.buildIosHandle;
    const style.SelectionMagnifierBuilder android = style.buildAndroidMagnifier;
    const style.SelectionMagnifierBuilder ios = style.buildIosMagnifier;
    final selection = const core.Components().selectionStyle;
    expect(selection, isA<style.SelectionStyle>());
    expect((selection.handleBuilder, selection.magnifierBuilder), anyOf((androidHandle, android), (iosHandle, ios)));
  });

  test('工程名唯一，pubspec 的本地依赖只指向当前工作区的下层', () {
    for (final MapEntry(key: name, value: allowed) in graph.entries) {
      final spec = File('${path(name)}/pubspec.yaml');
      final source = spec.readAsStringSync();
      expect(RegExp(r'^name: (\w+)', multiLine: true).firstMatch(source)?[1], name);
      final deps = RegExp(r'^  (\w+):\s*\n    path: (\S+)', multiLine: true).allMatches(source);
      expect(deps.map((m) => m[1]), unorderedEquals(allowed), reason: name);
      for (final dep in deps) {
        expect(
          spec.absolute.uri.resolve('${dep[2]}/'),
          Directory(path(dep[1]!)).absolute.uri.normalizePath(),
          reason: name,
        );
      }
      for (final blocked in graph.keys.where((dep) => !allowed.contains(dep))) {
        expect(source, isNot(matches(RegExp('^  $blocked:', multiLine: true))), reason: name);
      }
    }
  });

  test('测试目录跟随源码，跨包回归按被测模块归档', () {
    final misplaced = <String>[];
    for (final name in graph.keys) {
      final workspace = name == 'flutter_platform_ui';
      final owners = workspace || name == 'benchmarks' ? graph[name]! : {name};
      final tests = Directory('${path(name)}/test').absolute;
      for (final file in _sources(tests.path)) {
        if (!file.path.endsWith('_test.dart')) continue;
        final relative = file.absolute.uri.path.substring(tests.uri.path.length);
        final slash = relative.lastIndexOf('/');
        if (slash < 0) {
          // 包入口和示例入口可直接放在 test/，根工程另有工作区级架构检查。
          if (workspace || File('${path(name)}/lib/${relative.replaceFirst('_test.dart', '.dart')}').existsSync()) {
            continue;
          }
        } else {
          final module = relative.substring(0, slash);
          if (owners.any((owner) => Directory('${path(owner)}/lib/$module').existsSync())) continue;
          // 基准可在被测模块下加一层场景目录，同处存放对照组、报告和数据。
          if (name == 'benchmarks' && module.contains('/')) {
            final parent = module.substring(0, module.lastIndexOf('/'));
            if (owners.any((owner) => Directory('${path(owner)}/lib/$parent').existsSync())) continue;
          }
        }
        misplaced.add('${path(name)}/test/$relative');
      }
    }
    expect(misplaced, isEmpty, reason: '请将测试移动到对应 lib/ 模块的同名 test/ 目录');
  });

  final directive = RegExp(r'^\s*(?:import|export|part)\s+[^;]+;', multiLine: true);
  final quoted = RegExp(r'''['"]([^'"]+)['"]''');

  test('示例测试只从 core_widgets 公开入口获取工作区组件', () {
    final entries = {for (final entry in publicEntries['core_widgets']!) 'package:core_widgets/$entry'};
    for (final file in _sources('example/test')) {
      final lines = directive.allMatches(file.readAsStringSync());
      for (final match in lines.expand((line) => quoted.allMatches(line[0]!))) {
        final uri = Uri.parse(match[1]!);
        if (uri.scheme == 'package' && publicEntries.containsKey(uri.pathSegments.first)) {
          expect(entries, contains(match[1]), reason: file.path);
        }
      }
    }
  });

  test('每个入口只导出所属目录的声明，子目录的 index 也不能转导其他目录', () {
    final exports = RegExp(r'^\s*export\s+[^;]+;', multiLine: true);
    for (final package in publicEntries.keys) {
      final lib = Directory('${path(package)}/lib').absolute;
      for (final file in _sources(lib.path)) {
        final name = file.uri.pathSegments.last;
        final entry = file.parent.uri == lib.uri;
        if (entry) expect(publicEntries[package], contains(name));
        final owner = !entry
            ? file.parent.uri
            : switch (name) {
                'material2_ui.dart' => lib.uri.resolve('src/'),
                'event.dart' => lib.uri.resolve('src/events/'),
                'style.dart' => lib.uri.resolve('src/styles/'),
                _ => lib.uri.resolve('src/${name.replaceFirst('.dart', '')}/'),
              };
        for (final line in exports.allMatches(file.readAsStringSync())) {
          for (final match in quoted.allMatches(line[0]!)) {
            final target = match[1]!;
            final reason = '${file.path} → $target';
            if (entry && name == 'flutter_widgets.dart') {
              expect(target, 'package:flutter/widgets.dart', reason: reason);
            } else {
              expect(file.uri.resolve(target).toString(), startsWith(owner.toString()), reason: reason);
            }
          }
        }
      }
    }
  });

  test('性能基准集中在 benchmarks，其他包不再单独计时或维护 benchmark 目录', () {
    final misplaced = <String>[];
    final timed = RegExp(r'\bStopwatch\s*\(');
    final named = RegExp(r'(^|_)(benchmark|performance|perf_guard)_test\.dart$');
    for (final name in graph.keys.where((name) => name != 'benchmarks')) {
      final folder = path(name);
      final legacy = Directory('$folder/benchmark');
      if (legacy.existsSync()) misplaced.addAll(_sources(legacy.path).map((file) => file.path));
      for (final file in _sources('$folder/test')) {
        final filename = file.uri.pathSegments.last;
        if (!filename.endsWith('_test.dart')) continue;
        if (named.hasMatch(filename) || timed.hasMatch(file.readAsStringSync())) misplaced.add(file.path);
      }
    }
    expect(misplaced, isEmpty, reason: '请把独立性能测试放到 packages/benchmarks/test 下');
  });

  test('内核不依赖独立组件，Text 不依赖 Icon 和加载器', () {
    const prefix = 'package:core_widgets/';
    final lib = Directory('packages/core_widgets/lib').absolute.uri;
    final iconWidget = lib.resolve('src/cores/icon/icon.dart');
    final visited = <Uri>{};

    // 按引用文件解析相对路径，允许内核自己的 div/icon/，同时防止通过聚合入口绕回组件。
    void visit(Uri file) {
      if (!visited.add(file)) return;
      final lines = directive.allMatches(File.fromUri(file).readAsStringSync());
      for (final match in lines.expand((line) => quoted.allMatches(line[0]!))) {
        final path = match[1]!;
        final target = path.startsWith(prefix) ? lib.resolve(path.substring(prefix.length)) : file.resolve(path);
        if (target.scheme != 'file') continue;
        visit(target);
      }
    }

    visit(lib.resolve('cores.dart'));
    final widgetDir = lib.resolve('src/widgets/').path;
    expect(visited.where((file) => file.path.startsWith(widgetDir)), isEmpty);
    expect(visited, isNot(contains(lib.resolve('widgets.dart'))));
    expect(visited, contains(iconWidget));
    visited.clear();
    visit(lib.resolve('src/cores/text.dart'));
    expect(visited, isNot(contains(iconWidget)));
    expect(visited, isNot(contains(lib.resolve('src/cores/icon/loader.dart'))));
  });

  test('各层只允许依赖公开入口，条件导入、转导和 part 都不能绕过边界', () {
    final errors = <String>[];
    final coreLib = Directory('packages/core_widgets/lib').absolute.uri;
    final baseEntry = coreLib.resolve('base_widgets.dart');
    final styleEntry = coreLib.resolve('style.dart');
    final styles = coreLib.resolve('src/styles/').path;
    final baseDir = coreLib.resolve('src/base_widgets/').path;
    final baseStyles = coreLib.resolve('src/styles/base/').path;
    final coreEntries = publicEntries['core_widgets']!.map(coreLib.resolve).toSet();
    // 样式入口汇总了 Base 的样式，内核不能通过该入口反向依赖基础组件。
    bool isBase(Uri file) =>
        file == baseEntry || file == styleEntry || file.path.startsWith(baseDir) || file.path.startsWith(baseStyles);

    for (final MapEntry(key: name, value: allowed) in graph.entries) {
      if (name == 'flutter_platform_ui' || name == 'benchmarks') continue;
      final lib = Directory('${path(name)}/lib');
      for (final entry in publicEntries[name] ?? const <String>{}) {
        final file = File('${lib.path}/$entry');
        expect(file.existsSync(), isTrue, reason: file.path);
      }
      for (final file in _sources(lib.path)) {
        final source = file.readAsStringSync();
        final inBase = isBase(file.absolute.uri);
        if (name == 'core_widgets') {
          final code = source.replaceAll(RegExp(r'//[^\n]*'), '');
          if (RegExp(r'\b(SelectionGlobalConfig|Material2Ui|M2Components|Material2Root)\b').hasMatch(code)) {
            errors.add('${file.path}: 底层不应读取静态或品牌预设');
          }
          if (!inBase && RegExp(r'\b(class|typedef)\s+(Button|Card)\b').hasMatch(code)) {
            errors.add('${file.path}: Button 和 Card 只在基础组件层定义');
          }
        }
        for (final line in directive.allMatches(source)) {
          for (final match in quoted.allMatches(line[0]!)) {
            final target = Uri.parse(match[1]!);
            if (target.scheme == 'dart') continue;
            // 同包后仍保持单向依赖：Base 只能经公开入口使用内核，内核和 widgets 不依赖 Base。
            if (name == 'core_widgets' && (target.scheme.isEmpty || target.path.startsWith('core_widgets/'))) {
              final local = target.scheme.isEmpty
                  ? file.absolute.uri.resolveUri(target)
                  : coreLib.resolve(target.path.substring('core_widgets/'.length));
              final allowed = file.absolute.uri == styleEntry
                  ? local.path.startsWith(styles)
                  : inBase == isBase(local) ||
                        inBase && coreEntries.contains(local) ||
                        file.absolute.uri.path.startsWith(baseStyles) && local.path.startsWith(styles);
              if (!allowed) errors.add('${file.path} → $target');
            }
            if (target.scheme != 'package') {
              if (!file.absolute.uri.resolveUri(target).toString().startsWith(lib.absolute.uri.toString())) {
                errors.add('${file.path} → $target');
              }
              continue;
            }
            final pkg = target.pathSegments.first;
            if (graph.containsKey(pkg) &&
                pkg != name &&
                (!allowed.contains(pkg) || !publicEntries[pkg]!.any((entry) => target.path == '$pkg/$entry'))) {
              errors.add('${file.path} → $target');
            }
            if (target.path == 'flutter/material.dart' ||
                target.path == 'flutter/cupertino.dart' ||
                target.path.startsWith('flutter/src/') ||
                (pkg == 'url_launcher' && name != 'material2_ui')) {
              errors.add('${file.path} → $target');
            }
          }
        }
      }
    }
    expect(errors, isEmpty);
  });

  test('聚合入口的模块显式限定名称，组件与样式模块不重复导出同一名称', () {
    for (final entry in ['cores.dart', 'base_widgets.dart']) {
      final lib = File('packages/core_widgets/lib/$entry');
      final modules = RegExp(r"export '([\w/]+)/index\.dart';").allMatches(lib.readAsStringSync());
      expect(modules, isNotEmpty);
      final names = <String>{};
      for (final module in modules) {
        final index = File('${lib.parent.path}/${module[1]}/index.dart');
        final source = index.readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
        final exports = RegExp(r'^export\s+[^;]+;', multiLine: true).allMatches(source);
        expect(exports, isNotEmpty, reason: index.path);
        for (final directive in exports) {
          final show = RegExp(r'\bshow\s+([\w\s,]+);').firstMatch(directive[0]!);
          expect(show, isNotNull, reason: index.path);
          for (final name in show![1]!.split(',')) {
            expect(names.add(name.trim()), isTrue, reason: '${index.path} 重复导出 ${name.trim()}');
          }
        }
      }
    }
  });

  test('基础组件与应用统一使用过滤后的 Widget，原生重名类型显式加前缀', () {
    final native = RegExp(r'''import\s+['"]package:flutter/widgets\.dart['"]\s+as\s+\w+\s+show\s+[\w,\s]+;''');
    final direct = RegExp(
      r'''^(import|export)\s+['"]package:flutter/(?:widgets\.dart|material\.dart|cupertino\.dart|src/widgets/)''',
      multiLine: true,
    );
    final violations = <String>[];
    final sources = [
      File('packages/core_widgets/lib/base_widgets.dart'),
      ..._sources('packages/core_widgets/lib/src/base_widgets'),
      File('packages/core_widgets/test/base_widgets_test.dart'),
      ..._sources('packages/core_widgets/test/src/base_widgets'),
      ..._sources('packages/core_widgets/test/support'),
      for (final folder in ['packages/material2_ui', 'example']) ...[
        ..._sources('$folder/lib'),
        ..._sources('$folder/test'),
      ],
      ..._sources('test'),
    ];
    for (final file in sources) {
      if (direct.hasMatch(file.readAsStringSync().replaceAll(native, ''))) violations.add(file.path);
    }
    expect(violations, isEmpty);
  });
}
