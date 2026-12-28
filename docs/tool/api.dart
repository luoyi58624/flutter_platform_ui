import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

import 'notes.dart';

/// 只决定阅读顺序。公开范围由包入口的实际导出决定，未归类的新增类型会导致检查失败。
const _pages = {
  'scroll/api': (
    'Scroll API',
    'Scroll ScrollPhysics AndroidScrollPhysics IosScrollPhysics OverscrollBuilder ScrollMotion ScrollObserver ScrollScope',
  ),
  'scroll/driver': ('滚动位置与控制器', 'ScrollDriver ScrollHostPosition'),
  'scroll/items': (
    '虚拟列表与网格',
    'VirtualList VirtualListController VirtualGrid VirtualMasonry VirtualPadding VirtualPaintOrder ExtentIndex',
  ),
  'scroll/axes': (
    '双轴视口',
    'TwoAxisScroll TwoAxisViewportBuilder TwoAxisScrollbar',
  ),
  'scroll/nested': (
    '滚动接力与分页',
    'NestedScroll NestedScrollParent ScrollDeltaSource PageView PageDriver',
  ),
  'scroll/refresh': (
    '下拉刷新',
    'RefreshController Refresher RefresherBuilder RefreshSnapshot RefreshIndicatorStatus AndroidRefresher IosRefresher',
  ),
  'scroll/bars': (
    '滚动条',
    'Scrollbar ScrollbarBuilder ScrollbarTrackTap NoScrollbar ThemedScrollbar AndroidScrollbar IosScrollbar DesktopScrollbar',
  ),
  'event/engine': ('EventEngin API', 'EventEngin'),
  'event/config': (
    '引擎配置与回调',
    'Event EventConfig KeyboardActivation EventHandler CancelEventHandler StopPropagation',
  ),
  'event/details': (
    '事件详情',
    'EventDetails PositionedEventDetails GestureDetails MotionEventDetails PointerEventDetails PanZoomEventDetails '
        'TapEventDetails LongPressEventDetails DragEventDetails ScaleEventDetails KeyEventDetails FocusEventDetails',
  ),
  'div/api': ('Div API', 'Div StyleContext InheritedVars'),
  'div/environment': (
    '环境、焦点与语义',
    'BreakpointProvider BreakpointData BreakpointContextExt ThemeModeProvider ThemeModeData KeepFocusScope Semantics SemanticsExt',
  ),
  'div/render': (
    '渲染与文本',
    'RenderDiv DivRenderObserver DivStyleBinding DivBorderPainter TextResolver TextPainter',
  ),
  'div/style': (
    'Style API',
    'Style StyleOptions TextOptions Dimension LengthKind UserSelect PointerEvents',
  ),
  'div/paint': (
    '边框、绘制与变换',
    'BoxShadow BorderStyle BorderSide BorderAlign Border Clipper Filter LinearGradient Outline Transform',
  ),
  'div/motion': (
    '过渡与动画',
    'Transition TransitionField Animation AnimationDirection AnimationFillMode',
  ),
  'div/resolved': (
    '样式解析与结果',
    'StyleEngin ResolvedStyle InheritedBox ResolvedBox',
  ),
};

/// 从 docs 运行。默认只读核对；显式指定 --write 才生成参考页和独立示例目录。
Future<void> main(List<String> args) async {
  if (args.isNotEmpty &&
      (args.length != 1 ||
          !const {'--check', '--write'}.contains(args.single))) {
    throw ArgumentError('dart run tool/api.dart [--check | --write]');
  }
  void sync(String path, String content) {
    final file = File(path);
    final result = '${content.trimRight()}\n';
    if (file.existsSync() &&
        file.readAsStringSync().replaceAll('\r\n', '\n') == result) {
      return;
    }
    if (args.contains('--write')) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(result);
      stdout.writeln('更新 $path');
    } else {
      stderr.writeln('$path 未同步；在 docs 下执行 dart run tool/api.dart --write');
      exitCode = 1;
    }
  }

  sync('lib/preview.g.dart', _previewIndex());
  final root = Directory('../packages/core_widgets/lib')
      .resolveSymbolicLinksSync();
  final contexts = AnalysisContextCollection(includedPaths: [root]);
  try {
    final session = contexts.contexts.first.currentSession;
    final exports = <String, (String, Element)>{};
    for (final entry in const {
      'cores': ['src/cores/div/', 'src/cores/style/', 'src/cores/scroll/'],
      'widgets': ['src/widgets/page_view.dart'],
      'foundation': ['src/foundation/extent_index.dart'],
      'event': ['src/events/event.dart'],
      'style': ['src/styles/style/'],
    }.entries) {
      final path = 'package:core_widgets/${entry.key}.dart';
      final library =
          await session.getLibraryByUri(path) as LibraryElementResult;
      for (final type in library.element.exportNamespace.definedNames2.values) {
        final uri = type.library!.uri.toString();
        if (entry.value.any(
          (prefix) => uri.startsWith('package:core_widgets/$prefix'),
        )) {
          exports[type.displayName] = (path, type);
        }
      }
    }
    final names = _pages.values.expand((page) => page.$2.split(' ')).toList();
    final missing = exports.keys.toSet().difference(names.toSet());
    final removed = names.toSet().difference(exports.keys.toSet());
    if (missing.isNotEmpty ||
        removed.isNotEmpty ||
        names.length != names.toSet().length) {
      throw StateError('检查 _pages 的归类：新导出 $missing，已移除 $removed，或存在重复条目。');
    }

    var count = 0;
    for (final page in _pages.entries) {
      final (title, order) = page.value;
      final out = StringBuffer(
        '<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->\n\n# $title\n\n',
      );
      final types = order.split(' ').map((name) => exports[name]!);
      out.writeln('```dart');
      for (final path in types.map((e) => e.$1).toSet()) {
        out.writeln("import '$path';");
      }
      out.writeln('```\n');
      out.writeln('${pageNotes[page.key]}\n');
      for (final (_, type) in types) {
        count += _writeType(out, type);
      }
      sync('docs/${page.key}.md', out.toString());
    }
    stdout.writeln(
      '${_pages.length} 页 · ${exports.length} 个导出 · $count 个成员（含构造、覆写及标注接口）',
    );
  } finally {
    await contexts.dispose();
  }
}

/// el_docs 只在 Web 预览工程中生成入口。独立 Flutter 目录复用相同的注解和函数引用，不创建 Widget。
String _previewIndex() {
  final unit = parseString(content: File('lib/preview.dart').readAsStringSync())
      .unit;
  final out = StringBuffer(
    '''// 由 tool/api.dart 生成，请修改 preview.dart 中的 @Preview。
import 'package:flutter/widget_previews.dart';

import 'preview.dart';

// dart format off
/// 按声明顺序列出所有可单独打开的文档示例。
const exampleIndex = [
''',
  );
  for (final fn in unit.declarations.whereType<FunctionDeclaration>()) {
    final annotations = fn.metadata.where((a) => a.name.name == 'Preview');
    if (annotations.isEmpty) continue;
    final id = fn.name.lexeme;
    final preview = annotations.single.toSource().substring(1);
    out.writeln("  (id: '$id', preview: $preview, build: $id),");
  }
  return (out..writeln('];')).toString();
}

/// 包含生成 mixin 注入的 copyWith / merge。覆写项保留最近声明，不展开 Flutter 基类。
Iterable<Element> _members(InstanceElement type) sync* {
  yield* type.fields.where((field) => !field.isOriginGetterSetter);
  yield* type.getters.where((getter) => getter.isOriginDeclaration);
  yield* type.setters.where((setter) => setter.isOriginDeclaration);
  yield* type.methods;
  if (type is InterfaceElement) {
    // 列表的公共字段由未单独导出的 VirtualItems 声明，跟随各具体类型展示。
    if (type.supertype?.element.displayName == 'VirtualItems') {
      yield* _members(type.supertype!.element);
    }
    for (final mixin in type.mixins.reversed) {
      if (mixin.element.library.uri.scheme == 'package' &&
          mixin.element.library.uri.pathSegments.first == 'core_widgets') {
        yield* _members(mixin.element);
      }
    }
  }
}

String _signature(Element e, {bool wrap = false}) {
  final flags = switch (e) {
    ConstructorElement() => [
      if (e.isConst) 'const',
      if (e.isFactory) 'factory',
    ],
    FieldElement() => [
      if (e.isStatic) 'static',
      if (e.isConst) 'const' else if (e.isFinal) 'final',
    ],
    ExecutableElement() when e.isStatic => ['static'],
    _ => <String>[],
  };
  final text = e.displayString(
    preferTypeAlias: true,
    includePositionalParameterNames: true,
    multiline: wrap,
  );
  return [...flags, text].join(' ').replaceAll('<in ', '<');
}

String _description(Element e) {
  final doc = e.documentationComment;
  if (doc == null) return '';
  return doc
      .replaceAll(RegExp(r'^/// ?', multiLine: true), '')
      .trim()
      .replaceAll(RegExp(r'\s*\n\s*'), ' ')
      .replaceAllMapped(RegExp(r'\[([\w.]+)\]'), (m) => '`${m[1]}`')
      .replaceAll(r'\<', '<')
      .replaceAll(r'\>', '>')
      .replaceAll('<', '&lt;')
      .replaceAll('|', r'\|');
}

int _writeType(StringBuffer out, Element type) {
  final name = type.displayName;
  out.writeln('## $name {#${name.toLowerCase()}}\n');
  out.writeln('${_description(type)}\n');
  if (type is! InstanceElement) {
    out.writeln('`${_signature(type)}`\n');
    return 0;
  }
  if (type is ExtensionElement) {
    out.writeln('扩展于 `${type.extendedType.getDisplayString()}`。\n');
  } else if (type case ClassElement(supertype: final parent?)) {
    final base = parent.element.displayName;
    if (base != 'Object' && base != 'VirtualItems') {
      final prefix =
          parent.element.library.uri.toString().startsWith('package:flutter/')
          ? 'flutter.'
          : '';
      out.writeln('继承 `$prefix$base` 的成员；下列为本类型声明或覆写的接口。\n');
    }
  }

  final members = <String, Element>{};
  if (type is InterfaceElement && type is! EnumElement) {
    for (final ctor in type.constructors.where((c) => !c.isPrivate)) {
      // 纯静态入口的隐式构造器既不能直接调用，也不能被外部子类调用。
      if (type is ClassElement &&
          type.isAbstract &&
          type.isFinal &&
          ctor.isOriginImplicitDefault) {
        continue;
      }
      members[ctor.displayName] = ctor;
    }
  }
  for (final m in _members(type).where((m) => !m.isPrivate)) {
    members.putIfAbsent('${m.kind}:${m.displayName}', () => m);
  }

  const header = '| 声明 | 说明 |\n| --- | --- |';
  final rows = StringBuffer(), signatures = StringBuffer();
  for (final e in members.values) {
    final label = e.displayName;
    final info = e.metadata;
    final status = info.hasInternal
        ? '内部协作'
        : info.hasProtected
        ? '仅子类'
        : info.hasVisibleForTesting
        ? '仅测试'
        : '';
    var comment = _description(e);
    if (comment.isEmpty) {
      comment = memberNotes['$name.$label'] ?? memberNotes[label] ?? '';
      if (comment.isEmpty && e is ConstructorElement) {
        comment = type is ClassElement && type.isAbstract
            ? '供子类初始化。'
            : '创建 `$name`。';
      }
      if (comment.isEmpty) {
        throw StateError('请补充 $name.$label 的 Dart 文档注释或 notes.dart 说明');
      }
    }
    final compact = _signature(e);
    final long = compact.length > 100;
    if (long) signatures.writeln('${_signature(e, wrap: true)}\n');
    if (sections['$name.$label'] case final title?) {
      rows.writeln('\n### $title\n\n$header');
    }
    var shown = long ? '${label.replaceFirst('.new', '')}(…)' : compact;
    if (name == 'Event' && e is FieldElement && label.startsWith('on')) {
      shown = label;
      comment =
          '$comment<br>`${compact.substring(0, compact.length - label.length - 1)}`';
    }
    rows.writeln(
      '| `$shown` | ${status.isEmpty ? '' : '**$status** · '}$comment |',
    );
  }
  if (signatures.isNotEmpty) {
    out.writeln(
      '::: details 展开 $name 的完整长签名与默认参数\n```dart\n${signatures.toString().trimRight()}\n```\n:::\n',
    );
  }
  if (rows.isNotEmpty) {
    out.writeln('$header\n$rows');
  }
  return members.length;
}
