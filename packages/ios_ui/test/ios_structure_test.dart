@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  final root = Directory('lib/src').absolute;
  final files = <String, String>{
    for (final file in root.listSync(recursive: true, followLinks: false).whereType<File>())
      if (file.path.endsWith('.dart')) file.uri.path.substring(root.uri.path.length): file.readAsStringSync(),
  };

  test('组件按职责分目录，公开入口只导出分区入口', () {
    expect(files.keys.where((path) => !path.contains('/')), isEmpty);
    final entry = File('lib/ios_ui.dart').readAsStringSync();
    final exports = RegExp(r"export 'src/([^']+)';").allMatches(entry).map((m) => m[1]!);
    expect(
      exports,
      containsAll(['app/index.dart', 'components/index.dart', 'menus/index.dart', 'presentation/index.dart']),
    );
    for (final path in exports) {
      expect(path, endsWith('/index.dart'));
      expect(files, contains(path));
    }
  });

  test('版本外观与组件入口成组，控件不单独判断版本号', () {
    final versions = CupertinoVersion.values.map((v) => v.name).toSet();
    final folders = <String>{};
    final versionCheck = RegExp(r'\.(' + versions.join('|') + r')\b');
    for (final MapEntry(key: path, value: source) in files.entries) {
      if (!path.startsWith('app/') && path != 'components/skin/index.dart') {
        final code = source.replaceAll(RegExp(r'//[^\n]*'), '');
        expect(code, isNot(contains(versionCheck)), reason: '$path 应从 ControlSkin 读取当前外观');
      }
      final slash = path.lastIndexOf('/');
      final name = path.substring(slash + 1, path.length - '.dart'.length);
      if (!versions.contains(name)) continue;
      folders.add(path.substring(0, slash));
      expect(source, contains("part of 'index.dart';"), reason: path);
    }
    expect(
      folders,
      containsAll(['app', 'components/skin', 'components/basic/button', 'components/navigation/tab_bar']),
    );
    for (final folder in folders) {
      for (final version in versions) {
        expect(files, contains('$folder/$version.dart'));
        expect(files['$folder/index.dart'], contains("part '$version.dart';"), reason: folder);
      }
    }
  });
}
