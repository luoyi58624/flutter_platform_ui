import 'package:core_widgets/base_widgets.dart' show Input, InputState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/win/windows/index.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../test_app.dart';

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  late WinWindowController desktop;
  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 780);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(winTestApp());
    desktop = tester.widget<WinWindowManager>(find.byType(WinWindowManager)).controller;
  }

  Finder key(String name) => find.byKey(ValueKey(name));
  Finder label(String name) => find.byWidgetPredicate((w) => w is Div && w.child == name);
  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String title) async {
    await click(tester, find.bySemanticsLabel('搜索'));
    expect(tester.testTextInput.hasAnyClients, isTrue);
    // IME 可以在搜索列表下一帧重建前就提交，必须以这次提交的文字为准。
    tester.testTextInput.enterText(title);
    await tester.testTextInput.receiveAction(.done);
    await tester.pumpAndSettle();
    expect(desktop.active?.title, title);
  }

  testWidgets('从搜索逐一打开桌面应用，默认和最小窗口均能布局', (tester) async {
    await mount(tester);
    for (final title in const [
      '此电脑',
      '文件资源管理器',
      '网络',
      '控制面板',
      '回收站',
      'Google Chrome',
      '终端',
      'Git Bash',
      'MobaXterm',
      'WebStorm',
      'Visual Studio Code',
      'Visual Studio',
      'el_example',
      '风景.png',
      '说明.txt',
      'Microsoft Edge',
      'GitHub',
      'Microsoft Store',
      '记事本',
      '计算器',
      '设置',
      '任务管理器',
      'Windows 安全中心',
      '邮件',
      '照片',
      '日历',
      '相机',
      'Xbox',
      'Word',
      'Excel',
      'PowerPoint',
      '用户',
      '下载',
      '文档',
      '图片',
      '音乐',
      '视频',
    ]) {
      await open(tester, title);
      final window = desktop.active!;
      expect(window.child, isA<Div>());
      expect((window.child as Div).child, isNot(isA<Image>()));
      window.setBounds(const Rect.fromLTWH(100, 100, 220, 120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: title);
      window.close();
      await tester.pumpAndSettle();
    }
  }, variant: windows);

  testWidgets('资源管理器进入文档目录，修改文稿后关闭再打开仍在同一会话，任务管理器结束窗口', (tester) async {
    await mount(tester);
    await open(tester, '此电脑');
    await click(tester, key('file-docs'));
    await click(tester, key('file-document'));
    expect(desktop.active!.title, '说明.txt');
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('一段新内容');
    desktop.active!.close();
    await tester.pumpAndSettle();
    await click(tester, key('file-document'));
    expect(tester.state<InputState>(find.byType(Input)).text, '一段新内容');
    await open(tester, '任务管理器');
    await click(tester, key('end-document'));
    expect(desktop.windows.map((w) => w.title), ['此电脑', '任务管理器']);
  }, variant: windows);

  testWidgets('终端提交后清空输入，连续命令不会沿用上次的文本', (t) async {
    await mount(t);
    await open(t, '终端');
    for (final value in ['第一条', '第二条']) {
      expect(t.testTextInput.hasAnyClients, isTrue);
      t.testTextInput.enterText('echo $value');
      await t.pump();
      await t.testTextInput.receiveAction(.done);
      await t.pumpAndSettle();
      expect(label(value), findsOne);
      expect(t.state<InputState>(find.byType(Input)).text, isEmpty);
    }
  }, variant: windows);

  testWidgets('商店百万列表按需构建并在最小化还原后保留滚动位置', (tester) async {
    await mount(tester);
    await open(tester, 'Microsoft Store');
    await click(tester, label('百万列表'));
    final catalog = key('catalog-百万列表');
    final list = find.descendant(of: catalog, matching: find.bySubtype<VirtualList>());
    expect(tester.widget<VirtualList>(list).itemCount, 1000000);
    expect(find.descendant(of: catalog, matching: find.byType(Image)).evaluate().length, lessThan(50));
    await tester.drag(catalog, const Offset(0, -400));
    await tester.pumpAndSettle();
    final scroll = find.descendant(of: catalog, matching: find.byType(ScrollScope));
    double offset() => tester.widget<ScrollScope>(scroll).main.pixels;
    final scrolled = offset();
    expect(scrolled, greaterThan(0));
    final store = desktop.active!;
    store.minimize();
    await tester.pumpAndSettle();
    store.activate();
    await tester.pumpAndSettle();
    expect(offset(), scrolled);
  }, variant: windows);

  testWidgets('组件展厅、计算器与设置会响应实际操作', (tester) async {
    await mount(tester);
    await open(tester, 'el_example');
    await click(tester, key('gallery-count'));
    expect(label('点击  1'), findsOneWidget);
    await open(tester, '计算器');
    for (final k in ['6', '×', '7', '=']) {
      await click(tester, key('calc-$k'));
    }
    expect(tester.widget<Text>(key('calculator-result')).data, '42');
    await open(tester, '设置');
    await click(tester, key('toggle-显示桌面图标'));
    expect(find.byType(BoxSelectable), findsNothing);
    await click(tester, key('toggle-显示桌面图标'));
    expect(find.byType(BoxSelectable), findsNWidgets(15));
  }, variant: windows);
}
