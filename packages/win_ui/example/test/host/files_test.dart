import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/host/control.dart';
import 'package:win_example/src/host/explorer.dart';
import 'package:win_example/src/host/machine.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';
import 'control_source.dart';
import 'source.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late ControlSource source;
  late DeskHarness d;
  Finder action(String caption) => find.byWidgetPredicate((w) => w is WinButton && w.child == caption);
  const folder = TestMachine.downloads;
  const HostItem text = (path: ControlSource.text, created: 101);

  Future<void> setup(WidgetTester t, {bool narrow = false}) async {
    source = ControlSource();
    d = DeskHarness(t, Applications.build, machine: source, useHost: true, dark: narrow);
    await d.mount();
    addTearDown(() => unawaited(source.updates.close()));
    if (narrow) d.session.prefs.update((p) => p.textScale = 1.5);
    final window = d.session.launch(.explorer);
    if (narrow) window.setBounds(const .fromLTWH(20, 36, 340, 245));
    await d.settle();
    await d.press(.keyL, ctrl: true);
    await d.type(folder, enter: true);
    expect(d.key('host-file-使用说明.txt'), findsOne);
  }

  testWidgets('开始菜单位置直达本机目录；导航树展开不重复读盘、过滤联接并可键盘收起', (t) async {
    source = ControlSource();
    addTearDown(() => unawaited(source.updates.close()));
    d = DeskHarness(t, Applications.build, machine: source, useHost: true);
    await d.mount();
    d.session.openPlace(.downloads);
    await d.settle();
    Finder node([String? name]) => find.byKey(
      ValueKey<Object>((origin: 'downloads', path: name == null ? folder : LocalPath.child(folder, name))),
    );
    expect(d.key('host-file-使用说明.txt'), findsOne);
    expect(source.reads, 1);
    expect(node('项目资料'), findsNothing);
    await d.click(node());
    await d.press(.arrowRight);
    expect(node('项目资料'), findsOne);
    expect(node('链接目录'), findsNothing);
    expect(source.reads, 1);
    await d.press(.arrowLeft);
    expect(node('项目资料'), findsNothing);
    await d.press(.arrowRight);
    await d.click(node('项目资料'));
    expect(source.reads, 2);
    expect(source.watched, 1);
    expect(d.key('host-file-使用说明.txt'), findsNothing);
    await d.press(.arrowLeft, alt: true);
    expect(d.key('host-file-使用说明.txt'), findsOne);
    expect(source.calls, isEmpty);
  });

  testWidgets('新建、改名、确认前取消和回收，操作完成后按真实名称重新选中', (t) async {
    await setup(t);
    await d.press(.keyN, ctrl: true, shift: true);
    await d.type('CON.txt', enter: true);
    expect(source.calls, isEmpty);
    await d.type('会议记录', enter: true);
    expect(source.calls.single, ('new', folder, '会议记录', true));
    expect(d.key('host-file-会议记录'), findsOne);
    await d.press(.f2);
    await d.type('会议纪要', enter: true);
    expect(source.calls.last, ('rename', (path: r'D:\下载\会议记录', created: 901), '会议纪要'));
    expect(d.key('host-file-会议纪要'), findsOne);
    await d.press(.delete);
    expect(DeskLabels.containing('Windows 回收站'), findsOne);
    await d.save('live-recycle');
    await d.press(.escape);
    expect(source.calls, hasLength(2));
    await d.click(d.key('host-file-会议纪要'), right: true);
    await d.click(DeskLabels.text('删除(D)'));
    await d.click(action('移到回收站'));
    expect(source.calls.skip(2), ['recycle', (path: r'D:\下载\会议纪要', created: 901)]);
    expect(d.key('host-file-会议纪要'), findsNothing);
    await d.press(.keyZ, ctrl: true);
    await d.click(action('还原'));
    expect(source.calls.last, ('restore', 567));
    await d.press(.keyZ, ctrl: true);
    expect(action('还原'), findsNothing);
    d.window.close();
    await d.settle();
  });

  testWidgets('文件关联、可执行文件确认、右键剪切、多个窗口和剪贴板更新', (t) async {
    await setup(t);
    await d.click(d.key('host-file-使用说明.txt'), twice: true);
    expect(source.calls.single, ('open', text));
    await d.click(d.key('host-file-记事本.exe'), twice: true);
    expect(DeskLabels.text('打开本机文件'), findsOne);
    await d.press(.escape);
    expect(source.calls, hasLength(1));
    await d.click(d.key('host-file-使用说明.txt'), right: true);
    await d.save('live-files');
    await d.click(DeskLabels.text('剪切(T)'));
    expect(source.calls.skip(1), ['cut', text]);
    await d.press(.keyN, ctrl: true);
    expect(find.byType(HostExplorer), findsNWidgets(2));
    await d.press(.keyL, ctrl: true);
    await d.type(r'D:\文档', enter: true);
    await d.press(.keyV, ctrl: true);
    expect(source.calls.last, 'preview');
    expect(DeskLabels.containing(text.path), findsOne);
    source.clipboard = const .new(88, false, [r'D:\other.txt']);
    await d.click(action('移动'));
    expect(source.calls.last, ('paste', r'D:\文档', 43));
    expect(DeskLabels.containing('剪贴板内容已改变'), findsOne);
    await d.press(.escape);
    d.session.toggleHost();
    await d.settle();
  });

  testWidgets('全选、多选、目录空白处右键、刷新后旧选区不指向被替换的文件', (t) async {
    await setup(t);
    await d.click(d.key('host-file-使用说明.txt'));
    await d.press(.keyC, ctrl: true);
    expect(source.calls, ['copy', text]);
    await d.press(.arrowDown, shift: true);
    expect(DeskLabels.containing('已选择 2 个项目'), findsOne);
    await d.press(.keyX, ctrl: true);
    expect(source.calls, hasLength(5));
    await d.press(.keyA, ctrl: true);
    expect(DeskLabels.containing('已选择 7 个项目'), findsOne);
    final rect = t.getRect(d.key('host-file-使用说明.txt'));
    await t.tapAt(.new(rect.center.dx, rect.center.dy + 210), kind: .mouse, buttons: 2);
    await d.settle();
    expect(DeskLabels.text('新建(W)'), findsOne);
    expect(DeskLabels.text('删除(D)'), findsNothing);
    await d.press(.escape);
    await d.click(d.key('host-file-使用说明.txt'));
    source.folders[folder]![1] = const HostEntry('使用说明.txt', 0, 0, 0, created: 999);
    await d.press(.f5);
    await d.press(.delete);
    expect(DeskLabels.containing('Windows 回收站'), findsNothing);
    expect(source.calls, hasLength(5));
    d.window.close();
    await d.settle();
  });

  testWidgets('窄屏深色大字工具条，输入框编辑快捷键不能操作真实文件', (t) async {
    await setup(t, narrow: true);
    await d.click(d.key('host-file-使用说明.txt'));
    await d.press(.keyL, ctrl: true);
    await d.press(.keyA, ctrl: true);
    await d.press(.delete);
    expect(source.calls, isEmpty);
    expect(DeskLabels.containing('Windows 回收站'), findsNothing);
    await d.press(.escape);
    await d.save('live-narrow');
    d.window.close();
    await d.settle();
  });
}
