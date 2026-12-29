import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/controls/catalog.dart';
import 'package:win_example/src/controls/gallery.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/labels.dart';

void main() {
  test('目录的深链接和标题唯一，输入进程名、中文、类库名均能找到桌面入口', () {
    final samples = ControlSample.all;
    expect(samples.map((s) => s.id).toSet(), hasLength(samples.length));
    expect(samples.map((s) => s.title).toSet(), hasLength(samples.length));
    for (final sample in samples) {
      expect(sample.classes, isNotEmpty);
      for (final name in sample.classes) {
        final query = name.toLowerCase();
        expect(sample.matches(query), isTrue, reason: name);
      }
    }
    for (final name in ['WinControls.exe', '控件', 'win_ui']) {
      expect(DeskApp.search(name), contains(DeskApp.controls));
    }
  });

  testWidgets('桌面双击进入控件，Ctrl+F 按类名打开，重复激活不丢失状态，副本单独重置', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final desktop = d.session;
    final shortcut = desktop.files.desktop.children.singleWhere((item) => item.target == 'controls');
    await d.click(d.key('desktop-${shortcut.id}'), twice: true);
    expect(find.byType(ControlGallery), findsOne);
    final home = d.window;
    await d.save('controls-home');
    await d.press(.keyF, ctrl: true);
    await d.type('WinSplitButton');
    expect(d.key('demo-actions'), findsOne);
    expect(d.key('demo-toggles'), findsNothing);
    await d.press(.enter);
    final original = d.window;
    expect(original.title, contains('按钮和命令'));
    await d.click(d.key('pin'));
    expect(t.widget<WinToggleButton>(d.key('pin')).value, isTrue);
    expect(desktop.launch(.controls), same(home));
    await d.settle();
    await d.click(d.key('demo-actions'));
    expect(d.window, same(original));
    expect(t.widget<WinToggleButton>(d.key('pin')).value, isTrue);
    await d.click(d.key('sample-style'));
    expect(t.widget<WinToggleButton>(d.key('pin')).value, isTrue);
    await d.click(d.key('sample-copy'));
    expect(desktop.running(.controls), hasLength(3));
    expect(d.window, isNot(same(original)));
    expect(t.widgetList<WinToggleButton>(d.key('pin')).map((w) => w.value), unorderedEquals([true, false]));
    d.window.close();
    original.activate();
    await d.settle();
    await d.click(d.key('sample-reset'));
    expect(t.widget<WinToggleButton>(d.key('pin')).value, isFalse);
    expect(desktop.launch(.controls, page: 'lists'), isNot(same(original)));
    await d.settle();
    expect(find.byType(WinListBox<int>), findsOne);
    expect(desktop.running(.controls), hasLength(3));
    await d.save('controls-windows');
  });

  testWidgets('目录无匹配时可以清空、搜索并打开另一个独立窗口', (t) async {
    final d = DeskHarness(t, Applications.build, dark: true);
    await d.mount(size: const .new(540, 460), scale: 2);
    d.session.launch(.controls);
    await d.settle();
    await d.press(.keyF, ctrl: true);
    await d.type('空目录测试');
    expect(DeskLabels.text('没有找到匹配的控件。'), findsOne);
    await d.press(.escape);
    expect(d.key('demo-actions'), findsOne);
    await d.press(.keyF, ctrl: true);
    await d.type('进度', enter: true);
    expect(d.window.title, contains('数值和进度'));
    await d.save('controls-compact');
  });

  testWidgets('菜单示例：Alt 入口、动态右键、复制粘贴与两种工具栏弹出菜单', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'menus');
    await d.settle();
    await d.press(.keyF, alt: true);
    final bar = t.state<MenuBarState>(find.byType(WinMenuBar));
    expect(bar.openedKey, '文件(F)');
    await d.save('sample-menu-bar');
    await d.press(.escape);
    await d.press(.escape);
    await d.click(d.key('sample-context'), right: true);
    expect(DeskLabels.text('粘贴(P)'), findsOne);
    await d.save('sample-menu-context');
    await d.click(DeskLabels.text('复制(C)'));
    await d.click(d.key('sample-context'), right: true);
    await d.click(DeskLabels.text('粘贴(P)'));
    WinListBox<int> list() => t.widget<WinListBox<int>>(find.byType(WinListBox<int>));
    expect(list().options, hasLength(4));
    await d.click(d.key('menu-new'));
    await d.click(DeskLabels.text('备忘录'));
    expect(list().options, hasLength(5));
    await d.click(d.key('menu-order'));
    await d.click(DeskLabels.text('名称（降序）'));
    expect(list().options.first.text, '本周安排.txt');
  });

  testWidgets('专用框不输出密码原文，热键框只编辑自己的组合，清空地址同步四段', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'fields');
    await d.settle();
    await d.click(d.key('password'));
    await d.type('example');
    expect(DeskLabels.text('已输入 7 个字符'), findsOne);
    expect(find.semantics.byValue('example'), findsNothing);
    await d.click(d.key('shortcut'));
    await d.press(.keyT, ctrl: true, shift: true);
    expect(t.widget<WinHotKeyBox>(d.key('shortcut')).value!.label, 'Ctrl+Shift+T');
    await d.click(find.byWidgetPredicate((w) => w is WinHyperlink && w.label == '清空地址'));
    expect(t.widget<WinIpAddressBox>(d.key('ipv4')).value, isEmpty);
    await d.save('sample-fields-edit');
  });

  testWidgets('对话框演示：任务命令、消息选择和属性应用有独立的返回结果', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'dialogs');
    await d.settle();
    await d.click(d.key('task'));
    await d.save('sample-task-dialog');
    await d.click(find.byType(WinCheckbox));
    await d.click(find.byType(WinCommandLink).last);
    expect(t.widget<WinInfoBar>(find.byType(WinInfoBar)).message, '保留两个文件 · 应用到所有冲突');
    await d.click(d.key('message'));
    await d.press(.keyN);
    expect(t.widget<WinInfoBar>(find.byType(WinInfoBar)).message, '消息框：否(N)');
    await d.click(d.key('properties'));
    await d.click(d.key('draft-readonly'));
    await d.press(.keyA, alt: true);
    await d.click(d.key('draft-readonly'));
    await d.press(.escape);
    expect(find.byType(WinPropertySheet<int>), findsNothing);
    expect(DeskLabels.text('只读'), findsOne);
  });

  testWidgets('数据页切换目录保留表头排序，不在视口挂载两千行文件', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'data');
    await d.settle();
    final table = t.widget<WinDetailsView>(find.byType(WinDetailsView)).controller;
    expect(table.data, hasLength(2048));
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '音乐 2048.mp3'), findsNothing);
    await d.click(DeskLabels.text('大小 (KB)'));
    final sorted = table.sortState;
    expect(sorted, isNotNull);
    final tree = find.byType(WinTree);
    await d.click(find.descendant(of: tree, matching: find.byWidgetPredicate((w) => w is Div && w.child == '图片')));
    expect(table.data, hasLength(512));
    expect(table.data.every((row) => row['kind'] == 'PNG'), isTrue);
    expect(table.sortState, sorted);
    await d.save('sample-data-filtered');
  });

  testWidgets('多文档关闭新页后仍是原来的编辑状态', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'documents');
    await d.settle();
    final editor = find.byType(WinTextEditor);
    final first = t.state<InputState>(editor);
    await d.click(editor);
    await d.type('此页内容保持独立');
    await d.click(d.button('新建标签页'));
    await d.click(editor);
    await d.type('不同内容');
    expect(t.state<InputState>(editor), isNot(same(first)));
    await d.click(find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '关闭 文档 1.txt'));
    expect(first.text, '此页内容保持独立');
    expect(first.mounted, isTrue);
    expect(t.state<InputState>(editor).text, isNot('不同内容'));
  });

  testWidgets('键入命令只更新示例控制台，历史回退并可清屏', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'console');
    await d.settle();
    final line = d.key('console-input');
    await d.click(line);
    await d.type('echo hello', enter: true);
    expect(DeskLabels.containing('Demo> echo hello\nhello'), findsOne);
    await d.press(.arrowUp);
    expect(t.state<InputState>(line).text, 'echo hello');
    await d.type('cls', enter: true);
    expect(DeskLabels.containing('Demo> echo hello'), findsNothing);
  });

  testWidgets('导航页从固定窗格折到窄屏时保留当前页和已读状态', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final w = d.session.launch(.controls, page: 'navigation');
    await d.settle();
    await d.click(d.key('goto-alerts'));
    await d.click(d.key('mark-read'));
    w.setBounds(const .fromLTWH(50, 20, 390, 446));
    await d.settle();
    expect(t.widget<WinButton>(d.key('mark-read')).disabled, isTrue);
    final pane = t.state<WinNavigationViewState<int>>(find.byType(WinNavigationView<int>));
    expect(pane.isPaneOpen, isFalse);
    await d.click(d.button('打开导航'));
    expect(pane.isPaneOpen, isTrue);
    await d.press(.escape);
    expect(pane.isPaneOpen, isFalse);
  });

  testWidgets('浮出表单按 Enter 修改提醒，关闭后按提示按钮执行一次', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'flyouts');
    await d.settle();
    await d.click(d.key('flyout-edit'));
    await d.type('准备附件', enter: true);
    expect(DeskLabels.text('准备附件'), findsOne);
    await d.click(d.key('flyout-tip'));
    await d.save('sample-tip');
    await d.click(find.byWidgetPredicate((w) => w is WinButton && w.child == '标记完成'));
    await d.click(d.key('flyout-tip'));
    expect(find.byWidgetPredicate((w) => w is WinButton && w.child == '恢复提醒'), findsOne);
    await d.press(.escape);
  });

  testWidgets('图标按类型和名称联合筛选；放大后切换图集重置倍数', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'icons');
    await d.settle();
    await d.click(d.key('stock'));
    await d.click(d.key('icon-query'));
    await d.type('warning');
    expect(t.widget<WinGridView<Enum>>(find.byType(WinGridView<Enum>)).options.single.value, WinStockSymbol.warning);
    d.window.close();
    d.session.launch(.controls, page: 'zoom');
    await d.settle();
    await d.click(d.button('放大'));
    final view = t.state<WinZoomViewState>(find.byType(WinZoomView));
    expect(view.zoom, 1.5);
    await d.click(find.byWidgetPredicate((w) => w is WinSelectionItem && w.semanticLabel == '暮色山谷'));
    expect(view.zoom, 1);
  });

  testWidgets('演示内层窗口可以贴靠、暂时隐藏、预览和跨桌面保留草稿', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final outer = d.session.launch(.controls, page: 'workspace');
    await d.settle();
    final manager = t.widget<WinWindowHost>(d.key('workspace-host')).manager;
    final note = manager[1]!;
    final photo = manager[2]!;
    await d.click(d.key('work-pair'));
    expect({note.mode, photo.mode}, {WinWindowMode.left, WinWindowMode.right});
    await d.click(d.key('inner-note-1'));
    await d.type('保留我的草稿');
    await d.click(d.key('work-desktop'));
    expect(note.minimized && photo.minimized, isTrue);
    await d.click(d.key('work-desktop'));
    await d.click(d.key('work-preview'));
    expect(find.byType(WinWindowPreview), findsNWidgets(2));
    await d.save('sample-workspace-peek');
    await d.press(.escape);
    await d.click(d.key('workspace-1'));
    expect(note.visible || photo.visible, isFalse);
    await d.click(d.key('work-new'));
    expect(manager.windows, hasLength(3));
    await d.click(d.key('workspace-0'));
    expect(t.state<InputState>(d.key('inner-note-1')).text, '保留我的草稿');
    expect(d.window, same(outer));
  });

  testWidgets('数字键清除、回退和确认；手动曲线不会空转', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'keypad');
    await d.settle();
    for (final key in ['1', '清除', '0', '3', '1', '退格', 'ok']) {
      await d.click(d.key('pad-$key'));
    }
    expect(DeskLabels.text('上次输入：03'), findsOne);
    d.window.close();
    d.session.launch(.controls, page: 'charts');
    await d.settle();
    int phase() => t.widget<WinHistoryChart>(find.byType(WinHistoryChart)).phase;
    final start = phase();
    await d.click(d.key('advance'));
    expect(phase(), start + 1);
    await t.pump(const .new(seconds: 5));
    expect(phase(), start + 1);
  });

  testWidgets('磁贴单击打开目标示例并保留原来的演示窗口', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'tiles');
    await d.settle();
    await d.click(d.key('launch-dates'));
    expect(d.window.title, contains('日期和时间'));
    expect(d.session.running(.controls), hasLength(2));
  });

  testWidgets('单选组和选择栏按实际纸张比例调整打印预览', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'selection');
    await d.settle();
    Size paper() => t.getSize(d.key('paper'));
    final initial = paper();
    expect(initial.height, greaterThan(initial.width));
    await d.click(d.key('横向'));
    expect(paper(), initial.flipped);
    await d.click(d.key('A5'));
    expect(paper().width, lessThan(initial.height));
    await d.click(d.key('灰度'));
    expect(DeskLabels.text('A5 · 横向 · 灰度'), findsOne);
  });

  testWidgets('翻页相册转向后保持选择，页码导航可直达末页并显示不足一页的结果', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'album');
    await d.settle();
    final album = find.byType(WinFlipView);
    await d.click(find.descendant(of: album, matching: find.byType(WinCommandButton)));
    expect(DeskLabels.text('2 / 8    暮色山谷'), findsOne);
    await d.click(d.key('direction'));
    expect(t.widget<WinPipsPager>(find.byType(WinPipsPager)).orientation, Axis.vertical);
    expect(t.widget<WinFlipView>(album).selectedIndex, 1);
    d.window.close();
    d.session.launch(.controls, page: 'paging');
    await d.settle();
    await d.click(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '第 125001 页，共 125001 页'));
    expect(DeskLabels.text('第 1000001–1000003 条，共 1000003 条'), findsOne);
    expect(t.widget<WinListBox<int>>(find.byType(WinListBox<int>)).options, hasLength(3));
  });

  testWidgets('工具带调整字号、开关荧光笔和锁定位置', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'rebar');
    await d.settle();
    await d.click(d.key('more-size'));
    expect(DeskLabels.text('24 px · 柠檬黄'), findsOne);
    await d.click(DeskLabels.text('荧光笔'));
    expect(DeskLabels.text('24 px · 未标记'), findsOne);
    await d.click(d.key('lock-tools'));
    expect(t.widget<WinRebar<String>>(find.byType(WinRebar<String>)).onReorder, isNull);
  });

  testWidgets('备份向导返回修改不会丢失复选状态，取消不写入，确认后只影响当前示例', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'wizard');
    await d.settle();
    await d.click(d.key('backup'));
    await d.click(d.key('include-images'));
    await d.press(.keyN, alt: true);
    await d.press(.keyB, alt: true);
    expect(t.widget<WinCheckbox>(d.key('include-images')).value, isTrue);
    await d.press(.escape);
    expect(DeskLabels.text('文档、图片'), findsNothing);
    await d.click(d.key('backup'));
    await d.click(d.key('include-images'));
    await d.press(.keyN, alt: true);
    await d.press(.keyN, alt: true);
    await d.save('sample-wizard-review');
    await d.press(.keyF, alt: true);
    expect(DeskLabels.text('文档、图片'), findsOne);
    expect(DeskLabels.text('当前计划'), findsOne);
  });

  testWidgets('万行列表按需读取：用链接往返首尾不受先前焦点和锚点影响', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'lists');
    await d.settle();
    final reports = d.key('reports');
    expect(t.widget<WinListBox<int>>(reports).options, isA<WinListSource<int>>());
    Finder item(int value) => find.descendant(of: reports, matching: find.byKey(ValueKey(value)));
    await d.click(item(3));
    await d.click(d.key('jump-report'));
    expect(item(9999).hitTestable(), findsOne);
    expect(item(3), findsNothing);
    await d.click(d.key('jump-report'));
    expect(item(0).hitTestable(), findsOne);
    expect(item(9999), findsNothing);
  });

  testWidgets('颜色光谱在色轮与平面之间共享通道和还原值', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'spectrum');
    await d.settle();
    final spectrum = find.byType(WinColorSpectrum);
    HSVColor value() => t.widget<WinColorSpectrum>(spectrum).value;
    final initial = value();
    await d.click(spectrum);
    expect(value().saturation, closeTo(0, .001));
    await d.press(.arrowUp);
    expect(value().saturation, closeTo(.01, .001));
    final current = value();
    await d.click(find.byKey(const ValueKey(WinSpectrumShape.box)));
    expect(value(), current);
    await d.click(d.key('restore-color'));
    expect(value(), initial);
  });

  testWidgets('写字板在选区上切换格式、撤销和重做，取消字体框保留原样', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'rich');
    await d.settle();
    final field = t.state<WinRichEditBoxState>(find.byType(WinRichEditBox));
    final sheet = t.getRect(find.byType(WinRichEditBox));
    expect(sheet.height, greaterThanOrEqualTo(248));
    await t.tapAt(sheet.bottomRight - const Offset(8, 8));
    await d.settle();
    expect(field.focused, isTrue);
    expect(field.selection.extentOffset, field.text.length);
    final original = field.runs;
    await d.click(d.key('rich-select'));
    await d.press(.keyI, ctrl: true);
    expect(field.runs.every((e) => e.format.italic), isTrue);
    expect(field.runs.last.end, field.text.length);
    await d.click(d.key('rich-undo'));
    expect(field.runs, original);
    await d.click(d.key('rich-redo'));
    expect(field.runs.every((e) => e.format.italic), isTrue);
    await d.click(d.key('rich-clear'));
    expect(field.runs, isEmpty);
    await d.click(d.key('rich-font'));
    expect(find.byType(WinDialog), findsOne);
    await d.press(.escape);
    expect(field.runs, isEmpty);
    expect(field.focused, isTrue);
    await d.click(find.byKey(const ValueKey(WinTextEffect.bold)));
    expect(field.runs.single.format.bold, isTrue);
  });

  testWidgets('字体预览仅接收已确认的字号与效果，恢复默认值同步常开列表', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'fonts');
    await d.settle();
    await d.click(d.key('20').hitTestable());
    expect(DeskLabels.text('20.0 磅'), findsOne);
    expect(t.widget<Text>(d.key('font-sample')).style?.fontFamily, isNull);
    await d.click(d.key('font-open'));
    await d.save('sample-choose-font');
    await d.press(.keyS, alt: true);
    await d.type('15');
    await d.press(.enter);
    expect(DeskLabels.text('15.0 磅'), findsOne);
    expect(t.widget<Text>(d.key('font-sample')).style?.fontFamily, isNull);
    await d.click(d.key('font-default'));
    expect(t.widget<WinSimpleComboBox>(find.byType(WinSimpleComboBox)).value, '18');
    expect(DeskLabels.text('18.0 磅'), findsOne);
  });

  testWidgets('快捷目录顺序按业务值联动，锁定后仍能更换选择', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'ordering');
    await d.settle();
    final box = d.key('folders-order');
    Finder item(String name) => find.descendant(of: box, matching: d.key(name));
    await d.click(item('文档'));
    await d.press(.arrowUp, alt: true);
    expect(DeskLabels.text('文档   ·   第 2 项，共 11 项'), findsOne);
    await d.click(d.key('folder-up'));
    expect(DeskLabels.text('文档   ·   第 1 项，共 11 项'), findsOne);
    await d.click(d.key('folder-lock'));
    await d.click(item('图片'));
    expect(DeskLabels.text('图片   ·   第 4 项，共 11 项'), findsOne);
    expect(t.widget<WinButton>(d.key('folder-down')).disabled, isTrue);
    expect(t.widget<WinDragListBox<String>>(box).onReorder, isNull);
  });

  testWidgets('页面设置仅在确认时切换方向，恢复默认值还原毫米边距', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'paper');
    await d.settle();
    await d.click(d.key('page-open'));
    await d.press(.keyA, alt: true);
    await d.press(.keyL, alt: true);
    await d.type('14.5', enter: true);
    final page = find.byType(WinPagePreview);
    expect(t.widget<WinPagePreview>(page).settings.landscape, isTrue);
    expect(t.widget<WinPagePreview>(page).settings.margins.left, 14.5);
    await d.click(d.key('page-default'));
    expect(t.widget<WinPagePreview>(page).settings, const WinPageSettings());
  });

  testWidgets('打印展示桌面虚拟设备和选区副本顺序，再打开取消不清空预览', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'print');
    await d.settle();
    final before = d.session.device.printer;
    await d.click(d.key('print-open'));
    await d.press(.keyS, alt: true);
    await d.press(.keyC, alt: true);
    await d.type('2');
    await d.press(.keyO, alt: true);
    await d.click(find.byWidgetPredicate((w) => w is WinButton && w.child == '确定'));
    expect(DeskLabels.text('3, 4, 5, 3, 4, 5'), findsOne);
    await d.click(d.key('print-open'));
    await d.press(.escape);
    expect(DeskLabels.text('3 页，2 份，共 6 页'), findsOne);
    expect(d.session.device.printer, before);
  });

  testWidgets('文件演示的另存为只写入虚拟文档，另开窗口也能打开，取消不改草稿', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'files');
    await d.settle();
    await d.click(d.key('demo-draft'));
    await d.type('示例中的文档');
    await d.click(d.key('file-save-demo'));
    expect(t.widget<WinFileDialog>(find.byType(WinFileDialog)).mode, WinFileDialogMode.save);
    await d.type('样本副本', enter: true);
    expect(d.session.files.resolve(r'文档\样本副本.txt')!.text, '示例中的文档');
    await d.click(d.key('file-folder-demo'));
    expect(t.widget<WinFileDialog>(find.byType(WinFileDialog)).mode, WinFileDialogMode.folder);
    await d.press(.escape);
    await d.click(d.key('sample-copy'));
    await d.click(d.key('file-open-demo').last);
    await d.type('样本副本.txt', enter: true);
    expect(t.widget<WinInput>(d.key('demo-draft').last).modelValue!.value, '示例中的文档');
  });

  testWidgets('日期范围支持跨月快捷选择，单击后可用 Shift 向前扩展', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'interval');
    await d.settle();
    await d.click(d.key('period-31'));
    expect(DeskLabels.text('2027 年 1 月 14 日'), findsOne);
    await d.click(d.key('2027年1月12日'));
    await d.press(.arrowUp, shift: true);
    expect(DeskLabels.text('8 天（含首尾）'), findsOne);
    expect(DeskLabels.text('2027 年 1 月 5 日'), findsOne);
  });

  testWidgets('替换演示：两处命中一起撤销，查找取用选中的词', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'find');
    await d.settle();
    final edit = t.state<InputState>(find.byType(WinTextEditor));
    final original = edit.text;
    await d.click(d.key('replace-open'));
    await d.click(d.key('note-all'));
    expect(DeskLabels.text('已替换 2 处。'), findsOne);
    await d.press(.escape);
    expect(edit.text, original.replaceAll('湖畔', '海边'));
    await d.click(d.key('replace-undo'));
    expect(edit.text, original);
    edit.setSelection(const .new(baseOffset: 0, extentOffset: 2));
    await d.click(d.key('find-open'));
    expect(t.widget<WinInput>(find.byType(WinInput)).value, '周六');
  });

  testWidgets('外观对照的数值联动，皮肤和高对比度只作用于预览区', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    d.session.launch(.controls, page: 'appearance');
    await d.settle();
    final left = d.key('aero-mute');
    final right = d.key('ten-mute');
    expect((ComponentProvider.of(t.element(left)) as WinComponents).win7, isTrue);
    expect((ComponentProvider.of(t.element(right)) as WinComponents).win7, isFalse);
    await d.click(left);
    expect(t.widget<WinCheckbox>(right).value, isTrue);
    expect(t.widget<WinSlider>(d.key('ten-volume')).onChanged, isNull);
    await d.click(d.key('ten-default'));
    expect(t.widget<WinCheckbox>(left).value, isFalse);
    await d.click(d.key('sample-style'));
    expect(WinFluent.of(t.element(right)), isTrue);
    expect(WinFluent.of(t.element(left)), isFalse);
    await d.click(d.key('appearance-high'));
    expect(MediaQuery.highContrastOf(t.element(left)), isTrue);
    expect(MediaQuery.highContrastOf(t.element(d.key('sample-reset'))), isFalse);
  });

  for (final sample in ControlSample.all) {
    testWidgets('窗口 ${sample.id}：启动、换肤、窄窗大字和关闭', (t) async {
      final d = DeskHarness(t, Applications.build);
      await d.mount();
      final w = d.session.launch(.controls, page: sample.id);
      await d.settle();
      expect(w.active, isTrue);
      expect(w.title, startsWith(sample.title));
      expect(find.byType(sample.child.runtimeType), findsOne);
      await d.save('sample-${sample.id}');
      await d.click(d.key('sample-style'));
      w.setBounds(const .fromLTWH(70, 60, 344, 344));
      t.platformDispatcher.textScaleFactorTestValue = 2;
      await d.settle();
      expect(d.key('sample-reset').hitTestable(), findsOne);
      expect(w.close(), isTrue);
      await d.settle();
      expect(d.session.running(.controls), isEmpty);
    });
  }
}
