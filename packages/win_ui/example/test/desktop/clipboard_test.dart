import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  test('历史容量、重复多选、删除、重启和回收：固定项不会挤掉下一次复制', () {
    final s = DesktopSession(buildContent: Applications.build);
    addTearDown(s.dispose);
    final f = s.files..historyEnabled = true;
    final a = f.create(f.documents, name: 'A.txt', kind: .text);
    final b = f.create(f.documents, name: 'B.txt', kind: .text);
    f.copy([a, b]);
    final id = f.clips.visible.single.id;
    f.clips.togglePin(id);
    f.copy([b, a]);
    expect(f.clips.visible.single.id, id);
    expect(f.clips.visible.single.pinned, isTrue);
    for (var i = 0; i < FileClipboardHistory.capacity + 2; i++) {
      f.copy([f.create(f.documents, name: '文件$i.txt', kind: .text)]);
      f.clips.togglePin(f.clips.visible.first.id);
    }
    expect(f.clips.visible.length, FileClipboardHistory.capacity);
    expect(f.clips.visible.first.pinned, isFalse);
    expect(f.clips.visible.first.entries, f.clipboard);
    expect(f.clips.visible.last.id, id);
    expect(f.clips.canPin, isFalse);
    f.recycleItems([a, b]);
    expect(f.clips.visible.any((c) => c.id == id), isFalse);
    f.purge([a]);
    f.restore([b]);
    expect(f.clips.visible.last.entries, [b]);
    s.restart();
    expect(f.clipboard, isEmpty);
    expect(f.clips.visible.length, FileClipboardHistory.capacity - 1);
    f.clips.remove(id);
    expect(f.clips.canPin, isTrue);
    f.historyEnabled = false;
    expect(f.clips.visible, isEmpty);
  });

  testWidgets('Win+V 开启历史、固定多项、清空后取消固定，Esc 不消费当前剪切', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount(size: const Size(960, 610));
    final f = d.session.files;
    await t.sendKeyDownEvent(.metaLeft);
    await t.sendKeyEvent(.keyV);
    await t.sendKeyUpEvent(.metaLeft);
    await d.settle();
    await d.click(d.key('enable-clips'));
    expect(f.historyEnabled, isTrue);
    expect(DeskLabels.text('剪贴板为空'), findsOne);
    final first = f.documents.children.take(2).toList();
    f.copy(first);
    final id = f.clips.visible.single.id;
    f.copy([f.pictures]);
    f.copy([f.create(f.documents, kind: .text, name: '周会纪要.txt')]);
    f.copy([f.downloads.children.first]);
    await d.settle();
    await d.click(d.key('clip-options-$id'));
    await d.save('clipboard-actions');
    await d.press(.home);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(f.clips.visible.last.pinned, isTrue);
    await d.save('clipboard-files');
    await d.click(d.key('clear-clips'));
    expect(f.clipboard, isEmpty);
    expect(f.clips.visible.single.entries, first);
    await d.click(d.button('取消固定'));
    await d.click(d.key('clear-clips'));
    expect(f.clips.visible, isEmpty);
    f.copy([first.first], cut: true);
    await d.press(.escape);
    expect(f.isCut(first.first), isTrue);
    expect(d.session.panel.value, ShellPanel.none);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Ctrl+Alt+V 只粘贴到活动目录，选中副本、冲突取消和撤销沿用资源管理器', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount(size: const Size(1060, 670));
    final s = d.session;
    final f = s.files..historyEnabled = true;
    final source = f.create(f.documents, kind: .text, name: '讨论稿.txt');
    f.save(source, '约定的内容');
    f.copy([source]);
    f.copy([f.pictures]);
    s.launch(.explorer, file: f.downloads);
    await d.settle();
    final model = (d.window.child as ExplorerApp).model;
    await d.press(.keyV, ctrl: true, alt: true);
    expect(s.panel.value, ShellPanel.clipboard);
    expect(DeskLabels.text('选择项目粘贴到“${f.downloads.name}”'), findsOne);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(s.panel.value, ShellPanel.none);
    final copy = model.selected.single;
    expect(copy.parent, f.downloads);
    expect(copy.name, source.name);
    expect(copy.text, source.text);
    expect(copy, isNot(same(source)));
    await d.click(d.key('ribbon-tab-home'));
    await d.click(d.key('ribbon-clipboard-history'));
    expect(s.panel.value, ShellPanel.clipboard);
    expect(d.key('ribbon-clipboard-history'), findsNothing);
    await d.click(d.key('clip-${f.clips.visible.first.id}'));
    expect(d.key('conflict-replace'), findsOne);
    await d.press(.escape);
    await d.press(.keyZ, ctrl: true);
    expect(f.available(copy), isFalse);
    expect(f.available(source), isTrue);
    model.navigate(f.computer);
    await d.settle();
    await d.press(.keyV, ctrl: true, alt: true);
    expect(DeskLabels.text('选择项目复制到示例剪贴板'), findsOne);
    await d.press(.end);
    await d.press(.enter);
    expect(f.clipboard, [f.pictures]);
    expect(f.desktop.children.any((e) => e.name == f.pictures.name), isFalse);
  });

  testWidgets('小屏大字滚动至末尾、删除、粘贴到虚拟桌面，设置清除保留固定项', (t) async {
    final d = DeskHarness(t, Applications.build);
    final s = d.session;
    s.prefs.shellDark = false;
    await d.mount(size: const Size(362, 342), scale: 1.65);
    final f = s.files..historyEnabled = true;
    for (var i = 0; i < FileClipboardHistory.capacity; i++) {
      f.copy([f.create(f.documents, name: '项目需求变更与测试记录 - ${i + 1}.txt', kind: .text)]);
    }
    final last = f.clips.visible.last;
    final previous = f.clips.visible.elementAt(FileClipboardHistory.capacity - 2);
    f.clips.togglePin(previous.id);
    s.show(.clipboard);
    await d.settle();
    await d.press(.end);
    await d.save('clipboard-compact');
    expect(d.key('clip-${last.id}').hitTestable(), findsOne);
    await d.press(.delete);
    expect(f.clips.visible.last.id, previous.id);
    await d.press(.enter);
    expect(f.desktop.children.any((e) => e.name == previous.entries.single.name), isTrue);
    f.clearClipboard(includeHistory: true, keepPinned: true);
    expect(f.clips.visible.single.id, previous.id);
  });
}
