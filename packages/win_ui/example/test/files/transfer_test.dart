import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/files/store.dart';

void main() {
  late FileStore fs;
  late Entry a, b, src, dst;
  Entry doc(Entry folder, String name, [String text = '']) => fs.create(folder, name: name, kind: .text, text: text);
  setUp(() {
    fs = FileStore();
    a = fs.create(fs.desktop, name: '发出');
    b = fs.create(fs.documents, name: '接收');
    src = doc(a, 'readme.txt', '新内容');
    dst = doc(b, 'README.TXT', '旧内容');
  });
  tearDown(() => fs.dispose());

  test('计划无副作用，取消和全跳过不消耗剪贴板；同目录复制不询问，不修改扩展名', () {
    fs.copy([src], cut: true);
    final plan = fs.planPaste(b);
    expect(plan.conflicts.single.target, dst);
    expect(src.parent, a);
    expect(fs.isCut(src), isTrue);
    expect(plan.apply(.skip), isEmpty);
    expect(fs.isCut(src), isTrue);
    expect(b.children, [dst]);
    expect(fs.undoLabel, '撤销新建');
    fs.copy([src]);
    final duplicate = fs.planPaste(a);
    expect(duplicate.conflicts, isEmpty);
    expect(duplicate.apply(.replace).single.name, 'readme (2).txt');
    expect(fs.clipboard, [src]);
    fs.copy([src], cut: true);
    expect(fs.paste(a), [src]);
    expect(fs.clipboard, isEmpty);
    expect(src.name, 'readme.txt');
  });

  test('只替换被确认的文件，复制替换与目标索引在同一次撤销和重做中恢复', () {
    final end = doc(b, 'end.txt');
    final plan = fs.planTransfer([src], b, move: false);
    final copy = plan.apply(.replace).single;
    expect(copy, isNot(src));
    expect(copy.text, '新内容');
    expect(fs.available(dst), isFalse);
    expect(() => plan.apply(.replace), throwsA(isA<FileProblem>()));
    fs.undo();
    expect(b.children, [dst, end]);
    expect(dst.text, '旧内容');
    expect(fs.available(copy), isFalse);
    fs.redo();
    expect(b.children, [end, copy]);
    expect(a.children, [src]);
  });

  test('合并多层目录，部分剪切逐项选替换、跳过、保留两者，撤销保持原索引及不相关文件', () {
    final sub = fs.create(a, name: '打包'), old = fs.create(b, name: '打包');
    final nested = fs.create(sub, name: '嵌套'), other = fs.create(old, name: '嵌套');
    final x = doc(nested, 'x'), ox = doc(other, 'x');
    final y = doc(sub, 'y.txt'), oy = doc(old, 'y.txt');
    final z = doc(sub, 'z.ini'), oz = doc(old, 'z.ini');
    final left = doc(old, '保留.txt');
    fs.copy([src, sub, nested, z], cut: true);
    final plan = fs.planPaste(b);
    expect(plan.conflicts.map((e) => e.source), [src, x, y, z]);
    expect(plan.apply(.replace, choices: {y: .skip, z: .keepBoth}), [src, old]);
    expect(fs.clipboard, [sub]);
    expect(sub.children, [y]);
    expect(other.children, [x]);
    expect(z.name, 'z (2).ini');
    expect(old.children, [other, oy, oz, left, z]);
    expect(fs.available(nested), isFalse);
    fs.undo();
    expect(a.children, [src, sub]);
    expect(sub.children, [nested, y, z]);
    expect(nested.children, [x]);
    expect(z.name, 'z.ini');
    expect(other.children, [ox]);
    expect(b.children, [dst, old]);
    expect(old.children, [other, oy, oz, left]);
    fs.redo();
    expect(other.children, [x]);
    expect(sub.children, [y]);
    expect(fs.paste(b), [old]);
    expect(fs.available(sub), isFalse);
    expect(fs.clipboard, isEmpty);
  });

  test('冲突确认期间改动原件或切换剪贴板，整个操作拒绝旧决定', () {
    final extra = doc(a, '新项目');
    fs.copy([src, extra], cut: true);
    final plan = fs.planPaste(b);
    fs.save(dst, '另一个窗口正在写入');
    expect(() => plan.apply(.replace), throwsA(isA<FileProblem>()));
    expect(a.children, [src, extra]);
    expect(b.children, [dst]);
    final retry = fs.planPaste(b);
    fs.copy([dst]);
    expect(() => retry.apply(.replace), throwsA(isA<FileProblem>()));
    expect(fs.clipboard, [dst]);
  });

  test('只读、不同类型和已存在的同名目录不可覆盖，即使同批包含其他可写文件也不能部分生效', () {
    final extra = doc(a, '附加');
    fs.setAttributes(dst, readOnly: true);
    final plan = fs.planTransfer([extra, src], b, move: true);
    expect(plan.conflicts.single.canReplace, isFalse);
    expect(() => plan.apply(.replace), throwsA(isA<FileProblem>()));
    expect(a.children, [src, extra]);
    expect(b.children, [dst]);
    final folder = fs.create(a, name: '资料');
    final other = doc(b, '资料');
    final mixed = fs.planTransfer([folder], b, move: false);
    expect(mixed.conflicts.single.canReplace, isFalse);
    expect(mixed.apply(.keepBoth).single.name, '资料 (2)');
    expect(fs.available(other), isTrue);
  });

  test('多处搜索结果同名指向同一个目标，仅替换一次，其余全部保留，不会覆盖同批源文件', () {
    final other = doc(fs.desktop, 'readme.txt');
    final plan = fs.planTransfer([src, other], b, move: true);
    expect(plan.conflicts, hasLength(1));
    expect(plan.apply(.replace), [src, other]);
    expect(b.children, [src, other]);
    expect(other.name, 'readme (2).txt');
    fs.undo();
    final inside = fs.planTransfer([src, dst], b, move: true);
    expect(inside.conflicts, isEmpty);
    inside.apply(.replace);
    expect(b.children, [dst, src]);
    expect(src.name, 'readme (2).txt');
  });
}
