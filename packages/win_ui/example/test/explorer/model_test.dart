import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/store.dart';

void main() {
  late FileStore fs;
  late DesktopPreferences prefs;
  late ExplorerModel a, b;

  setUp(() {
    fs = FileStore();
    prefs = DesktopPreferences();
    a = ExplorerModel(fs, prefs);
    b = ExplorerModel(fs, prefs, start: fs.documents);
  });

  tearDown(() {
    a.dispose();
    b.dispose();
    prefs.dispose();
    fs.dispose();
  });

  test('此电脑已知文件夹、英文物理路径、快速访问和运行别名引用同一份数据', () {
    a.navigate(fs.computer);
    expect(fs.favorites, hasLength(7));
    expect(a.rows, [...fs.favorites, ...fs.drives]);
    for (final folder in fs.favorites) {
      expect(fs.resolve('此电脑\\${folder.name}'), same(folder));
      expect(fs.resolve('This PC\\${folder.address}'), same(folder));
      expect(fs.resolve('%USERPROFILE%\\${folder.address}'), same(folder));
    }
    expect(fs.resolve('shell:3D Objects'), same(fs.objects));
    expect(fs.resolve(r'快速访问\下载'), same(fs.downloads));
    final work = fs.create(fs.objects, name: '角色模型');
    expect(fs.resolve(r'C:\Users\Windows\3D Objects\角色模型'), same(work));
    expect(fs.resolve(r'此电脑\3D 对象\角色模型'), same(work));
    a.navigate(work);
    expect(a.trail, [fs.computer, fs.objects, work]);
    a.ascend();
    expect(a.rows, [work]);
  });

  test('目录历史保留稳定身份、独立选区和视图，后退后导航不保留旧前进历史', () {
    final parent = fs.documents;
    final folder = parent.children.first;
    expect(a.quick, isTrue);
    a.navigate(parent);
    a.point(folder);
    a.navigate(folder);
    fs.rename(folder, '工作档案');
    expect(a.title, '工作档案');
    expect(a.trail, [fs.computer, parent, folder]);
    a.back();
    expect(a.selected, [folder]);
    expect(b.selected, isEmpty);
    a.forward();
    expect(a.folder, folder);
    a.ascend();
    expect(a.folder, parent);
    expect(a.selected, [folder]);
    a.ascend();
    expect(a.folder, fs.computer);
    expect(a.selected, [parent]);
    a.back();
    expect(a.canForward, isTrue);
    a.navigate(fs.pictures);
    a.changeView(.large);
    expect(a.canForward, isFalse);
    expect(b.layout, ExplorerLayout.details);
    expect(b.folder, parent);
  });

  test('输入搜索词不逐字挤满历史，清空恢复目录；文件扩展名和隐藏项实时更新', () {
    final text = fs.documents.children.firstWhere((e) => e.name == '待办事项.txt');
    b.point(text);
    for (final term in ['待', '待办', '待办事项']) {
      b.search(term);
    }
    expect(b.history.length, 2);
    expect(b.rows, [text]);
    expect(b.display(text), '待办事项');
    b.search('');
    expect(b.history.length, 1);
    expect(b.selected, [text]);
    b.search('*.ini');
    expect(b.rows, isEmpty);
    prefs.update((p) {
      p.showHidden = true;
      p.showExtensions = true;
    });
    expect(b.rows.single.name, 'desktop.ini');
    expect(b.display(text), '待办事项.txt');
    b.ascend();
    expect(b.selected, [text]);
    b.search('ext:txt');
    expect(b.rows.any((e) => e.parent != b.folder), isTrue);
  });

  test('从另一窗口移走目录后切回上级，历史跳过回收站里的项目，撤销恢复相同记录', () {
    final folder = fs.documents.children.first;
    final sub = fs.create(folder, name: '子目录');
    a.navigate(folder);
    a.navigate(sub);
    b.point(folder);
    fs.recycleItems([folder]);
    expect(a.folder, fs.documents);
    expect(b.selected, isEmpty);
    expect(a.previous, 0);
    fs.undo();
    expect(a.previous, 1);
    a.back();
    expect(a.folder, same(folder));
    expect(a.rows, contains(same(sub)));
  });

  test('多选锚点不漂移，Ctrl 键盘移动只更新焦点，排序不会破坏选择', () {
    final rows = b.rows;
    b.point(rows[1]);
    b.point(rows[4], shift: true);
    expect(b.selected, rows.sublist(1, 5));
    b.point(rows[2], shift: true);
    expect(b.selected, rows.sublist(1, 3));
    b.point(rows[3], control: true);
    b.point(rows[1], control: true);
    expect(b.selected, rows.sublist(2, 4));
    b.point(rows[0], control: true, keyboard: true);
    expect(b.current, rows[0]);
    expect(b.selected, rows.sublist(2, 4));
    b.order(.size, ascending: false);
    expect(b.selected, rows.sublist(2, 4));
    b.invert();
    expect(b.count, rows.length - 2);
    b.selectAll();
    expect(b.count, rows.length);
  });

  test('自然文件排序、文件夹优先，关闭最近项目不再展示文件', () {
    final folder = fs.create(fs.data, name: '测试目录');
    fs.create(folder, kind: .text, name: '项目10.txt');
    fs.create(folder, kind: .text, name: '项目2.txt');
    fs.create(folder, name: '文件夹');
    b.navigate(folder);
    expect(b.rows.map((e) => e.name), ['文件夹', '项目2.txt', '项目10.txt']);
    b.order(.name);
    expect(b.rows.map((e) => e.name), ['文件夹', '项目10.txt', '项目2.txt']);
    expect(a.rows, containsAll(fs.recent));
    prefs.update((p) => p.showRecent = false);
    expect(a.rows, fs.pinned);
  });
}
