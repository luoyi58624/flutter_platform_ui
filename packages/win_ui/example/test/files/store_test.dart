import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/files/store.dart';

void main() {
  late FileStore fs;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 4, 5, 9, 30);
    fs = FileStore(clock: () => now);
  });
  tearDown(() => fs.dispose());

  test('中英文绝对地址、环境别名、相对地址只解析虚拟文件', () {
    expect(fs.resolve(r'c:\Users\Windows\Desktop'), fs.desktop);
    expect(fs.resolve(r'C:\用户\Windows\文档'), fs.documents);
    expect(fs.resolve('%userprofile%/Pictures'), fs.pictures);
    expect(fs.resolve(r'..\下载', from: fs.documents), fs.downloads);
    expect(fs.resolve('此电脑'), fs.computer);
    expect(fs.resolve(r'\\127.0.0.1\share'), isNull);
    for (final entry in fs.computer.descendants) {
      expect(fs.resolve(entry.path), same(entry), reason: entry.path);
    }
  });

  test('快速访问递归搜索支持后缀和类型，隐藏文件可切换', () {
    final texts = fs.search(fs.quick, 'ext:txt').toList();
    expect(texts.map((file) => file.name), containsAll(['周会记录.txt', '下载记录.txt', '使用说明.txt']));
    expect(texts.every((file) => file.extension == '.txt'), isTrue);
    expect(fs.search(fs.documents, '*.xlsx'), hasLength(2));
    expect(fs.search(fs.profile, 'desktop.ini'), isEmpty);
    expect(fs.search(fs.profile, 'desktop.ini', showHidden: true).single.hidden, isTrue);
    expect(fs.search(fs.quick, '工作 kind:文件夹').single.name, '工作资料');
    expect(fs.search(fs.documents, '旅行 计划').single.kind, FileKind.word);
  });

  test('文件搜索：带空格引号、问号、排除、正文与日期范围按同一项求交，不越过目录边界', () {
    final direct = fs.create(fs.objects, kind: .text, name: 'Review Q1.txt', text: '明天 10 点');
    final nested = fs.create(fs.objects, name: '子目录');
    final other = fs.create(nested, kind: .text, name: 'Review Q2.txt', text: '明天 10 点和其他安排');
    fs.create(nested, kind: .text, name: 'Review Q21.txt');
    List<Entry> search(String query) => fs.search(fs.objects, query).toList();
    expect(search('name:"review q?.txt" -q2'), [direct]);
    expect(search('review -名称:q1 -Q21'), [other]);
    expect(search('内容："明天 10 点" ext:TXT'), [direct, other]);
    expect(search('明天'), isEmpty);
    expect(fs.search(fs.objects, '明天', contents: true), [direct, other]);
    expect(fs.search(fs.objects, '明天', recursive: false, contents: true), [direct]);
    expect(fs.search(fs.objects, 'ext:txt', exclude: {nested.id}), [direct]);
    expect(search('kind:文档 size:>10b modified:today'), [direct, other]);
    expect(search('类型:文本 大小:空').single.bytes, 0);
    expect(search('大小:<=1kb -kind:folder'), hasLength(3));
    expect(search('size:>=0.5MB'), isEmpty);
    now = DateTime(2026, 4, 6);
    expect(search('修改日期:昨天 -kind:folder'), hasLength(3));
    expect(search('date:本周'), isEmpty);
    expect(search('date:上周'), hasLength(4));
    expect(search('date:2026-04-01..2026/4/5'), hasLength(4));
    expect(search('date:2026-02-29'), isEmpty);
    expect(search('size:???'), isEmpty);
    expect(search('kind:文件夹'), [nested]);
    expect(FileSearchField.kind.replace('name:"A B" kind:folder -kind:image', '文档'), 'name:"A B" -kind:image 种类:文档');
    expect(FileSearchField.modified.read('datemodified:昨天'), '昨天');
    expect(FileSizeBand.of(16 * 1024), FileSizeBand.tiny);
    expect(FileSizeBand.of(16 * 1024 + 1), FileSizeBand.small);
    expect(FileSizeBand.of(6 * 1073741824), FileSizeBand.gigantic);
  });

  test('命名冲突不区分大小写，保留名及路径输入不产生半成品', () {
    final node = fs.create(fs.desktop, name: 'new.txt', kind: .text);
    final before = fs.desktop.children.length;
    for (final bad in ['', 'a:b', 'a/b', r'..\x', '..', 'NUL', 'com1.txT', 'a.', 'CON .txt', 'NEW.TXT']) {
      expect(() => fs.create(fs.desktop, name: bad), throwsA(isA<FileProblem>()), reason: bad);
    }
    expect(fs.desktop.children.length, before);
    fs.rename(node, 'NEW.TXT');
    expect(fs.unique(fs.desktop, 'new.txt'), 'new (2).txt');
    fs.undo();
    expect(node.name, 'new.txt');
    fs.undo();
    expect(fs.available(node), isFalse);
    fs.redo();
    expect(fs.available(node), isTrue);
    fs.create(fs.desktop);
    expect(fs.canRedo, isFalse);
  });

  test('批处理先验证所有项目，不能包含受保护位置或向自身子树移动', () {
    final a = fs.create(fs.documents), b = fs.create(a);
    final other = fs.create(fs.desktop);
    expect(() => fs.transfer([other, a], b, move: true), throwsA(isA<FileProblem>()));
    expect(other.parent, fs.desktop);
    expect(() => fs.recycleItems([other, fs.documents]), throwsA(isA<FileProblem>()));
    expect(fs.recycle.children, isEmpty);
    expect(a.parent, fs.documents);
    expect(b.parent, a);
  });

  test('剪贴板在窗口间复制独立的目录树，剪切粘贴一次后清空', () {
    final dir = fs.create(fs.data, name: '工作');
    final file = fs.create(dir, kind: .text, name: '草稿.txt', text: '正文');
    fs.copy([dir, file]);
    final duplicate = fs.paste(fs.desktop).single;
    final copy = duplicate.children.single;
    expect(copy.id, isNot(file.id));
    expect(copy.text, file.text);
    fs.save(copy, '独立版本');
    expect(file.text, '正文');
    fs.copy([copy], cut: true);
    expect(fs.isCut(copy), isTrue);
    expect(fs.paste(dir).single, same(copy));
    expect(copy.name, '草稿 (2).txt');
    expect(fs.clipboard, isEmpty);
    fs.undo();
    expect(copy.parent, duplicate);
    expect(copy.name, '草稿.txt');
    fs.redo();
    expect(copy.parent, dir);
  });

  test('分批删除的父子项可一并原位还原；撤销和重做保持顺序和原引用', () {
    final folder = fs.create(fs.documents);
    final a = fs.create(folder, name: 'A'), b = fs.create(folder, name: 'B'), c = fs.create(folder, name: 'C');
    fs.recycleItems([a, c]);
    expect(folder.children, [b]);
    fs.undo();
    expect(folder.children, [a, b, c]);
    fs.redo();
    fs.recycleItems([folder]);
    expect(fs.available(b), isFalse);
    fs.restore(fs.recycle.children);
    expect(a.parent, folder);
    expect(b.parent, folder);
    expect(c.parent, folder);
    expect(folder.parent, fs.documents);
    expect(fs.recycle.children, isEmpty);
    fs.undo();
    expect(fs.recycle.children, [a, c, folder]);
    fs.redo();
    expect(fs.available(folder), isTrue);
  });

  test('快速访问、最近访问及文件引用在删除/还原/清空时保持一致', () {
    final folder = fs.create(fs.downloads);
    final file = fs.create(folder, kind: .text);
    fs.pin(folder, true);
    fs.visit(file);
    fs.copy([file]);
    expect(fs.recent.first, file);
    fs.recycleItems([folder]);
    expect(fs.recent, isNot(contains(file)));
    expect(fs.pinned, isNot(contains(folder)));
    fs.restore([folder]);
    expect(fs.pinned, contains(folder));
    expect(fs.recent.first, file);
    fs.recycleItems([folder]);
    fs.purge(fs.recycle.children);
    expect(fs.clipboard, isEmpty);
    expect(fs.canUndo, isFalse);
    expect(fs.available(file, allowTrash: true), isFalse);
    expect(() => fs.save(file, '已移除'), throwsA(isA<FileProblem>()));
  });

  test('保存后字节数、修改时间、只读和撤销链保持一致', () {
    final file = fs.create(fs.data, kind: .text);
    final free = fs.data.freeBytes;
    now = now.add(const Duration(hours: 1));
    fs.save(file, '桌面');
    expect(file.modified, now);
    expect(file.bytes, 6);
    expect(fs.data.freeBytes, free - 6);
    fs.setAttributes(file, readOnly: true);
    expect(() => fs.save(file, '其他'), throwsA(isA<FileProblem>()));
    fs.undo();
    fs.undo();
    expect(file.text, isEmpty);
    expect(fs.data.freeBytes, free);
  });
}
