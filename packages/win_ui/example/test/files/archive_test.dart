import 'dart:convert';

import 'package:archive/archive.dart' as zip;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/files/store.dart';

void main() {
  late FileStore fs;
  late Entry a, b;
  setUp(() {
    fs = FileStore();
    a = fs.create(fs.desktop, name: '年度复盘');
    b = fs.create(a, name: '记录.txt', kind: .text, text: '会议记录\r\n' * 128);
    fs.create(a, name: '空目录');
  });
  tearDown(() => fs.dispose());

  test('多选压缩为可校验的标准 ZIP，路径、空目录、中文和压缩字节数与目录头一致', () {
    final result = fs.compress([a, b], fs.objects);
    expect(result.name, '年度复盘.zip');
    expect(result.children, hasLength(1));
    expect(result.children.single.count, 2);
    expect(result.zipBytes!.length, result.bytes);
    expect(() => result.zipBytes![0] = 0, throwsUnsupportedError);
    final decoder = zip.ZipDecoder();
    final decoded = decoder.decodeBytes(result.zipBytes!, verify: true);
    expect(decoded.files.map((e) => e.name), ['年度复盘/', '年度复盘/记录.txt', '年度复盘/空目录/']);
    expect(utf8.decode(decoded.files[1].content), b.text);
    final snapshot = result.children.single.children.first;
    expect(snapshot.compressedBytes, decoder.directory.fileHeaders[1].compressedSize);
    expect(snapshot.compressedBytes, lessThan(b.bytes));
    expect(fs.search(fs.objects, '记录.txt'), isEmpty);
    expect(fs.search(result, '记录.txt'), [snapshot]);
    expect(fs.resolve(snapshot.path), snapshot);
    expect(fs.byId(snapshot.id), snapshot);
    fs.undo();
    expect(fs.available(snapshot), isFalse);
    expect(fs.byId(snapshot.id), isNull);
    fs.redo();
    expect(fs.available(snapshot), isTrue);
  });

  test('压缩包内容独立且只读，提取和普通复制保留原始属性，撤销只撤回新目录', () {
    final archive = fs.compress([a], fs.objects);
    final dir = archive.children.single;
    final snapshot = dir.children.first;
    final original = b.text;
    fs.save(b, '后续编辑');
    expect(snapshot.readOnly, isTrue);
    expect(() => fs.save(snapshot, '不能编辑'), throwsA(isA<FileProblem>()));
    expect(() => fs.setAttributes(snapshot, readOnly: false), throwsA(isA<FileProblem>()));
    expect(() => fs.create(dir), throwsA(isA<FileProblem>()));
    expect(() => fs.copy([snapshot], cut: true), throwsA(isA<FileProblem>()));
    fs.copy([snapshot]);
    final copy = fs.paste(fs.objects).single;
    expect(copy.readOnly, isFalse);
    expect(copy.text, original);
    final unpacked = fs.extractArchive(archive, fs.objects, '解压');
    final editable = unpacked.children.single.children.first;
    expect(editable.text, original);
    expect(editable.readOnly, isFalse);
    expect(editable.compressedBytes, isNull);
    expect(editable, isNot(snapshot));
    fs.undo();
    expect(fs.available(editable), isFalse);
    expect(fs.available(snapshot), isTrue);
    fs.redo();
    fs.save(editable, '单独编辑');
    expect(snapshot.text, original);
  });

  test('新建空包后添加同名成员、嵌套包，拒绝自复制；撤销和重做同步字节及成员树', () {
    final archive = fs.create(fs.objects, kind: .archive);
    final empty = archive.zipBytes!;
    expect(zip.ZipDecoder().decodeBytes(empty).files, isEmpty);
    expect(() => fs.appendToArchive(archive, [archive]), throwsA(isA<FileProblem>()));
    final additions = fs.appendToArchive(archive, [b]);
    expect(additions.single.name, b.name);
    final first = archive.zipBytes;
    expect(first, isNot(same(empty)));
    final nested = fs.compress([a], fs.documents);
    fs.appendToArchive(archive, [b, nested]);
    final last = archive.zipBytes!;
    expect(archive.children.map((e) => e.name), ['记录.txt', '记录 (2).txt', '年度复盘.zip']);
    expect(zip.ZipDecoder().decodeBytes(last, verify: true).files.last.content, nested.zipBytes);
    fs.undo();
    expect(archive.zipBytes, same(first));
    expect(archive.children.single, additions.single);
    fs.undo();
    expect(fs.available(nested), isFalse);
    fs.undo();
    expect(archive.zipBytes, same(empty));
    expect(archive.children, isEmpty);
    fs.redo();
    fs.redo();
    fs.redo();
    expect(archive.zipBytes, same(last));
    expect(archive.bytes, last.length);
    expect(archive.children, hasLength(3));
    fs.copy([archive]);
    final duplicate = fs.paste(fs.objects).single;
    fs.appendToArchive(duplicate, [b]);
    expect(archive.children, hasLength(3));
    expect(duplicate.children, hasLength(4));
  });
}
