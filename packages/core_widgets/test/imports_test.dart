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
    'base_widgets.dart',
    'cores.dart',
    'event.dart',
    'extensions.dart',
    'flutter_widgets.dart',
    'foundation.dart',
    'style.dart',
    'widgets.dart',
  };

  final coreLib = Directory('lib').absolute.uri;
  final tests = Directory('test').absolute.uri;
  final components = coreLib.resolve('src/components/');
  // 这四个模块迁入 components，仍由 cores.dart 导出，测试目录也沿用原名。
  final coreComponents = {
    'src/cores/icon/': components.resolve('basic/icon/'),
    'src/cores/text/': components.resolve('basic/text/'),
    'src/cores/menu/': components.resolve('data/menu/'),
    'src/cores/floating_toolbar/': components.resolve('overlays/floating_toolbar/'),
  };
  bool isCoreComponent(Uri file) => coreComponents.values.any((dir) => file.path.startsWith(dir.path));
  bool isBaseComponent(Uri file) => file.path.startsWith(components.path) && !isCoreComponent(file);
  late final sources = {for (final file in _sources('lib')) file.absolute.uri: file.readAsStringSync()};
  late final testSources = {for (final file in _sources('test')) file.absolute.uri: file.readAsStringSync()};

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

  test('事件入口只提供配置，Div、Table、Tree 直接使用各自声明', () {
    void onTap(core.TapEventDetails details) {}
    final input = event.Event(config: const event.EventConfig(), onTap: onTap);
    expect(core.Div(event: input).event, same(input));
    const table = event.TableEvent();
    const tree = event.TreeEvent();
    expect(table.onRowTap, isNull);
    expect(tree.onNodeTap, isNull);
    expect(core.StopPropagation(child: core.Div()), isA<core.Div>());
  });

  test('基础组件和内核直接使用所属入口的绑定、快捷键与样式', () {
    expect(const base.Checkbox.toggle(), isA<widgets.ModelValue<bool>>());
    const item = core.MenuItem(title: '复制', shortcut: foundation.Shortcut.copy);
    expect(item.shortcut, same(foundation.Shortcut.copy));
    const view = style.Style(opacity: 0.5);
    const progress = core.Progress(color: flutter.Color(0xff123456), style: view, motion: .sweep);
    expect(progress.style, same(view));
    expect(progress.shape, core.ProgressShape.line);
    expect(progress.motion, core.ProgressMotion.sweep);
  });

  test('基础组件直接从 base_widgets 获取', () {
    expect(const base.Button(), isA<flutter.StatefulWidget>());
    expect(const base.Button(), isNot(isA<core.Div>()));
    expect(const base.Card(), isA<flutter.StatefulWidget>());
    expect(const base.Card(), isNot(isA<core.Div>()));
    expect(const base.Card().createState(), isA<base.CardState>());
    expect(const base.Input(), isA<widgets.ModelValue<String>>());
    expect(const base.ContextMenu(child: core.Div()).style, isNull);
  });

  test('内核选区预设使用 style 入口的句柄与放大镜', () {
    const style.SelectionHandleBuilder androidHandle = style.buildAndroidHandle;
    const style.SelectionHandleBuilder iosHandle = style.buildIosHandle;
    const style.SelectionMagnifierBuilder android = style.buildAndroidMagnifier;
    const style.SelectionMagnifierBuilder ios = style.buildIosMagnifier;
    final selection = const base.Components().selectionStyle;
    expect(selection, isA<style.SelectionStyle>());
    expect((selection.handleBuilder, selection.magnifierBuilder), anyOf((androidHandle, android), (iosHandle, ios)));
  });

  test('core_widgets 不依赖其他工作区工程', () {
    final spec = File('pubspec.yaml').readAsStringSync();
    expect(RegExp(r'^name: (\w+)', multiLine: true).firstMatch(spec)?[1], 'core_widgets');
    expect(spec, isNot(matches(RegExp(r'^    path:', multiLine: true))));
  });

  test('组件测试跟随源码目录，包入口和导入检查放在 test 目录', () {
    final directories = {'src/base_widgets/': components, ...coreComponents};
    final misplaced = <String>[];
    for (final file in testSources.keys) {
      final relative = file.path.substring(tests.path.length);
      if (!relative.endsWith('_test.dart') || relative == 'imports_test.dart') continue;
      final slash = relative.lastIndexOf('/');
      if (slash < 0) {
        if (publicEntries.contains(relative.replaceFirst('_test.dart', '.dart'))) continue;
      } else {
        final dir = relative.substring(0, slash + 1);
        final prefix = directories.keys.where(dir.startsWith).firstOrNull;
        final source = prefix == null
            ? coreLib.resolve(dir)
            : directories[prefix]!.resolve(dir.substring(prefix.length));
        if (Directory.fromUri(source).existsSync()) continue;
      }
      misplaced.add(relative);
    }
    expect(misplaced, isEmpty, reason: '请将测试移动到对应 lib/ 模块的同名 test/ 目录');
  });

  final directive = RegExp(r'^\s*(?:import|export|part)\s+[^;]+;', multiLine: true);
  final quoted = RegExp(r'''['"]([^'"]+)['"]''');

  test('测试的相对引用不能越过本包 test 目录', () {
    for (final MapEntry(key: file, value: source) in testSources.entries) {
      for (final line in directive.allMatches(source)) {
        for (final match in quoted.allMatches(line[0]!)) {
          final target = Uri.parse(match[1]!);
          if (target.scheme.isEmpty) {
            expect(file.resolveUri(target).path, startsWith(tests.path), reason: '$file → $target');
          }
        }
      }
    }
  });

  test('每个入口只导出所属目录的声明，子目录的 index 也不能转导其他目录', () {
    final exports = RegExp(r'^\s*export\s+[^;]+;', multiLine: true);
    final entries = sources.keys.where((file) => file.resolve('.') == coreLib);
    expect(entries.map((file) => file.pathSegments.last), unorderedEquals(publicEntries));
    for (final MapEntry(key: file, value: source) in sources.entries) {
      final name = file.pathSegments.last;
      final entry = file.resolve('.') == coreLib;
      final owner = !entry
          ? file.resolve('.')
          : switch (name) {
              'event.dart' => coreLib.resolve('src/events/'),
              'style.dart' => coreLib.resolve('src/styles/'),
              _ => coreLib.resolve('src/${name.replaceFirst('.dart', '')}/'),
            };
      for (final line in exports.allMatches(source)) {
        for (final match in quoted.allMatches(line[0]!)) {
          final target = match[1]!;
          final reason = '$file → $target';
          if (entry && name == 'flutter_widgets.dart') {
            expect(target, 'package:flutter/widgets.dart', reason: reason);
          } else if (entry && name == 'base_widgets.dart') {
            expect(isBaseComponent(file.resolve(target)), isTrue, reason: reason);
          } else if (entry && name == 'cores.dart') {
            final local = file.resolve(target);
            expect(local.path.startsWith(owner.path) || isCoreComponent(local), isTrue, reason: reason);
          } else {
            expect(file.resolve(target).toString(), startsWith(owner.toString()), reason: reason);
          }
        }
      }
    }
  });

  test('事件配置不能引入引擎、渲染宿主或手势实现', () {
    final configs = coreLib.resolve('src/events/').path;
    final implementation = RegExp(
      r'\b(EventEngin|EventInputBinding|GestureBinding|RenderBox|GestureRecognizer|Timer|Expando)\b',
    );
    for (final MapEntry(key: file, value: source) in sources.entries) {
      if (!file.path.startsWith(configs)) continue;
      expect(source, isNot(matches(implementation)), reason: file.path);
      expect(source, isNot(contains('/event/engin.dart')), reason: file.path);
      for (final part in RegExp(r"^part '([^']+)';", multiLine: true).allMatches(source)) {
        expect(part[1], endsWith('.g.dart'), reason: '配置只包含生成的 copy/merge：$file');
      }
    }
  });

  test('独立计时基准不混入组件回归测试', () {
    final misplaced = <String>[];
    final timed = RegExp(r'\bStopwatch\s*\(');
    final named = RegExp(r'(^|_)(benchmark|performance|perf_guard)_test\.dart$');
    if (Directory('benchmark').existsSync()) misplaced.addAll(_sources('benchmark').map((file) => file.path));
    for (final MapEntry(key: file, value: source) in testSources.entries) {
      final filename = file.pathSegments.last;
      if (!filename.endsWith('_test.dart')) continue;
      if (named.hasMatch(filename) || timed.hasMatch(source)) misplaced.add(file.path);
    }
    expect(misplaced, isEmpty, reason: '请把独立性能测试放到 packages/benchmarks/test 下');
  });

  /// 检查所有本包可达源文件，包含条件导入的每条分支、导出和 part。
  Set<Uri> reachable(String entry, {Uri? boundary}) {
    const prefix = 'package:core_widgets/';
    final visited = <Uri>{};

    // 按引用文件解析相对路径，允许内核自己的 div/icon/，同时防止通过聚合入口绕回组件。
    void visit(Uri file) {
      if (!visited.add(file) || file == boundary) return;
      final lines = directive.allMatches(sources[file]!);
      for (final match in lines.expand((line) => quoted.allMatches(line[0]!))) {
        final path = match[1]!;
        final target = path.startsWith(prefix) ? coreLib.resolve(path.substring(prefix.length)) : file.resolve(path);
        if (target.scheme != 'file') continue;
        visit(target);
      }
    }

    visit(coreLib.resolve(entry));
    return visited;
  }

  test('Div 直接导出读取入口，样式索引只列出引擎与公开配置', () {
    final exports = RegExp(r"^export '([^']+)'\s+show\s+([\w\s,]+);", multiLine: true);
    final div = sources[coreLib.resolve('src/cores/div/index.dart')]!;
    final entry = exports.allMatches(div).singleWhere((match) => match[1] == 'div.dart');
    expect(entry[2]!.split(',').map((name) => name.trim()), unorderedEquals(['Div', 'StyleContext']));
    final index = sources[coreLib.resolve('src/cores/div/style/index.dart')]!;
    final names = <String>[];
    final entries = exports.allMatches(index);
    for (final entry in entries) {
      expect(entry[1], isNot(startsWith('internal/')));
      names.addAll(entry[2]!.split(',').map((name) => name.trim()));
    }
    expect(entries.length, RegExp(r'^export\s', multiLine: true).allMatches(index).length);
    expect(
      names,
      unorderedEquals(const [
        'StyleEngin',
        'ThemeModeProvider',
        'ThemeModeData',
        'BreakpointProvider',
        'BreakpointContextExt',
        'BreakpointData',
      ]),
    );
  });

  test('StyleEngin 与 EventEngin 的传递依赖不能借助探针、状态源或聚合导出绕回宿主', () {
    const styleDir = 'src/cores/div/style/';
    const styleRoot = '${styleDir}engin/';
    const eventRoot = 'src/cores/div/event/';
    // engin 只从上层读取环境。Div 通过 internal 使用引擎，不能反过来。
    const environment = {'${styleDir}breakpoint.dart', '${styleDir}theme_mode.dart'};
    final shared = {'flutter_widgets.dart', 'src/foundation/benchmark_probe.dart'};
    for (final root in [styleRoot, eventRoot]) {
      final graph = reachable('${root}engin.dart');
      final paths = graph.map((uri) => uri.path.substring(coreLib.path.length)).toSet();
      final engine = root == styleRoot;
      expect(paths, contains(engine ? 'src/styles/style/variants.dart' : '${eventRoot}browser_context_menu_web.dart'));
      expect(paths, contains(engine ? 'src/styles/style/resolved.g.dart' : 'src/events/event.dart'));
      final unexpected = paths.where((path) {
        if (shared.contains(path) || path.startsWith(root)) return false;
        if (engine) return !environment.contains(path) && !path.startsWith('src/styles/style/');
        return !path.startsWith('src/events/') && path != 'src/foundation/focus/reason.dart';
      });
      expect(unexpected, isEmpty, reason: root);
    }
  });

  test('RenderDiv 的完整依赖图不经文本、选区或聚合入口绕回声明与交互', () {
    final paths = reachable('src/cores/div/render/render.dart')
        .map((uri) => uri.path.substring(coreLib.path.length))
        .toSet();
    expect(paths, containsAll(['src/cores/div/text/engine.dart', 'src/styles/style/resolved.dart']));
    final outside = paths.where((path) {
      if (path == 'flutter_widgets.dart' || path == 'src/foundation/benchmark_probe.dart') return false;
      if (path.startsWith('src/styles/style/')) return false;
      if (path.startsWith('src/cores/div/')) {
        final relative = path.substring('src/cores/div/'.length);
        return !relative.startsWith('render/') &&
            !relative.startsWith('text/') &&
            !relative.startsWith('icon/') &&
            !relative.startsWith('semantics/') &&
            !const {
              'style/breakpoint.dart',
              'style/theme_mode.dart',
              'style/engin/bit_mask.dart',
              'style/engin/field_spec.dart',
              'style/engin/builder.dart',
              'style/engin/inherited_vars.dart',
            }.contains(relative);
      }
      return path != 'src/cores/selection/core/participant.dart' && path != 'src/cores/selection/core/boundary.dart';
    });
    expect(outside, isEmpty);
  });

  test('内核不依赖独立组件，Text 不依赖 Icon 和加载器', () {
    final iconWidget = components.resolve('basic/icon/icon.dart');
    // Components 直接构造平台 State，允许依赖应用配置；其他路径不能绕到组件或其聚合入口。
    final app = components.resolve('app/index.dart');
    final visited = reachable('cores.dart', boundary: app);
    expect(visited.where(isBaseComponent), [app]);
    final widgetDir = coreLib.resolve('src/widgets/').path;
    expect(visited.where((file) => file.path.startsWith(widgetDir)), isEmpty);
    expect(visited, isNot(contains(coreLib.resolve('widgets.dart'))));
    expect(visited, contains(iconWidget));
    final textFiles = reachable('src/components/basic/text/text.dart');
    expect(textFiles, isNot(contains(iconWidget)));
    expect(textFiles, isNot(contains(components.resolve('basic/icon/loader.dart'))));
  });

  test('各层只允许依赖公开入口，条件导入、转导和 part 都不能绕过边界', () {
    final errors = <String>[];
    final baseEntry = coreLib.resolve('base_widgets.dart');
    final appEntry = components.resolve('app/index.dart');
    final styleEntry = coreLib.resolve('style.dart');
    final eventEntry = coreLib.resolve('event.dart');
    final events = coreLib.resolve('src/events/').path;
    final baseEvents = coreLib.resolve('src/events/base/').path;
    final styles = coreLib.resolve('src/styles/').path;
    final baseStyles = coreLib.resolve('src/styles/base/').path;
    final coreEntries = publicEntries.map(coreLib.resolve).toSet();
    // 样式和事件入口汇总了 Base 的配置，内核不能通过该入口反向依赖基础组件。
    bool isBase(Uri file) =>
        file == baseEntry ||
        file == styleEntry ||
        file == eventEntry ||
        isBaseComponent(file) ||
        file.path.startsWith(baseStyles) ||
        file.path.startsWith(baseEvents);

    for (final MapEntry(key: file, value: source) in sources.entries) {
      final inBase = isBase(file);
      final code = source.replaceAll(RegExp(r'//[^\n]*'), '');
      if (RegExp(r'\bSelectionGlobalConfig\b').hasMatch(code)) {
        errors.add('$file: 选区不能依赖全局配置');
      }
      if (!inBase && RegExp(r'\b(class|typedef)\s+(Button|Card)\b').hasMatch(code)) {
        errors.add('$file: Button 和 Card 只在基础组件层定义');
      }
      for (final line in directive.allMatches(source)) {
        for (final match in quoted.allMatches(line[0]!)) {
          final target = Uri.parse(match[1]!);
          if (target.scheme == 'dart') continue;
          if (target.scheme == 'package' && target.pathSegments.first != 'core_widgets') {
            if (target.path == 'flutter/material.dart' ||
                target.path == 'flutter/cupertino.dart' ||
                target.path.startsWith('flutter/src/') ||
                target.pathSegments.first == 'url_launcher') {
              errors.add('$file → $target');
            }
            continue;
          }
          // Base 通过公开入口使用内核。
          final local = target.scheme == 'package'
              ? coreLib.resolve(target.path.substring('core_widgets/'.length))
              : file.resolveUri(target);
          // 应用配置已移到 Base。内核仅从这一入口读取应用默认值，不导入具体控件。
          if (!inBase && local == appEntry) continue;
          final allowed = file == eventEntry
              ? local.path.startsWith(events)
              : file == styleEntry
              ? local.path.startsWith(styles)
              : inBase == isBase(local) ||
                    inBase && coreEntries.contains(local) ||
                    file.path.startsWith(baseStyles) && local.path.startsWith(styles);
          if (!local.toString().startsWith(coreLib.toString()) || !allowed) errors.add('$file → $target');
        }
      }
    }
    expect(errors, isEmpty);
  });

  test('聚合入口的模块显式限定名称，组件与样式模块不重复导出同一名称', () {
    for (final entry in ['cores.dart', 'base_widgets.dart']) {
      final modules = RegExp(r"export '([\w/]+)/index\.dart';").allMatches(sources[coreLib.resolve(entry)]!);
      expect(modules, isNotEmpty);
      final names = <String>{};
      for (final module in modules) {
        final index = coreLib.resolve('${module[1]}/index.dart');
        final source = sources[index]!.replaceAll(RegExp(r'//[^\n]*'), '');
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

  test('基础组件统一使用过滤后的 Widget，原生重名类型显式加前缀', () {
    final native = RegExp(r'''import\s+['"]package:flutter/widgets\.dart['"]\s+as\s+\w+\s+show\s+[\w,\s]+;''');
    final direct = RegExp(
      r'''^(import|export)\s+['"]package:flutter/(?:widgets\.dart|material\.dart|cupertino\.dart|src/widgets/)''',
      multiLine: true,
    );
    final violations = <String>[];
    final baseSources = [...sources.entries, ...testSources.entries].where((entry) {
      final path = entry.key.path;
      return isBaseComponent(entry.key) ||
          path.startsWith(tests.resolve('src/base_widgets/').path) ||
          path.endsWith('/base_widgets.dart') ||
          path.endsWith('/base_widgets_test.dart') ||
          path.startsWith(tests.resolve('support/').path);
    });
    for (final MapEntry(key: file, value: source) in baseSources) {
      if (direct.hasMatch(source.replaceAll(native, ''))) violations.add(file.path);
    }
    expect(violations, isEmpty);
  });
}
