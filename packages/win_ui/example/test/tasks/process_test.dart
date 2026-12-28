import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_example/src/ui.dart' show Text;
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  testWidgets('进程页分组、展开窗口、只终止子任务，刷新不丢选区且任务栏同步', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    final files = d.session.running(.explorer).toList();
    expect(d.model.apps, hasLength(4));
    expect(d.row(DeskApp.explorer), findsOne);
    expect(t.widget<WinButton>(d.primary).disabled, isTrue);
    expect(find.byType(WinHistoryChart), findsNothing);
    // 889×617 默认窗口的最后一列要完整收在垂直滚动条左边，不能留下半个字。
    final right = t.getRect(d.table).right - WinScrollFrame.thickness;
    expect(t.getRect(d.key('task-field-trend')).right, closeTo(right, 1));
    final row = d.row(DeskApp.explorer);
    final center = t.getCenter(row).dy;
    final icon = find.descendant(of: row, matching: find.byType(ShellIcon));
    final name = find.descendant(of: row, matching: find.byType(Text));
    expect(t.getCenter(icon).dy, closeTo(center, .51));
    expect(t.getCenter(name).dy, closeTo(center, .51));
    expect(t.getCenter(d.expand(DeskApp.explorer)).dy, closeTo(center, .51));
    await d.save('tasks-processes');
    await d.click(d.expand(DeskApp.explorer));
    expect(d.row(files.first.pid), findsOne);
    await d.click(d.row(files.first.pid));
    expect(d.controller.currentRowKey, files.first.pid);
    final before = d.model.tick;
    await t.pump(const Duration(milliseconds: 2600));
    await d.settle();
    expect(d.model.tick, greaterThan(before));
    expect(d.controller.currentRowKey, files.first.pid);
    await d.save('tasks-expanded');
    await d.click(d.primary);
    expect(files.first.window.closed, isTrue);
    expect(files.last.window.closed, isFalse);
    expect(d.session.running(.explorer), hasLength(1));
    expect(d.row(files.first.pid), findsNothing);
    await d.click(d.row(DeskApp.explorer));
    await d.click(d.primary);
    expect(d.session.running(.explorer), isEmpty);
    expect(d.model.apps, hasLength(3));
  });

  testWidgets('资源列首击降序，重排与拖动列宽不更改选择，方向键能揭示最后一行', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    await d.click(d.row(DeskApp.edge));
    final header = d.key('task-field-memory');
    await d.click(header);
    expect(d.controller.sortState?.ascending, isFalse);
    expect(d.controller.data.first['id'], DeskApp.edge);
    expect(d.row(TaskGroup.apps), findsNothing);
    expect(d.controller.currentRowKey, DeskApp.edge);
    await d.save('tasks-sorted');
    final x = t.getRect(header);
    final gesture = await t.startGesture(x.centerRight - const Offset(1, 0), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(25, 0));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.up();
    await d.settle();
    expect(t.getSize(header).width, greaterThan(x.width + 12));
    await d.click(d.row(DeskApp.edge));
    await d.press(LogicalKeyboardKey.end);
    expect(d.controller.currentRowKey, d.controller.data.last['id']);
    await d.press(LogicalKeyboardKey.home);
    expect(d.controller.currentRowKey, d.controller.data.first['id']);
    await d.click(header);
    expect(d.controller.sortState?.ascending, isTrue);
    expect(d.controller.data.last['id'], DeskApp.edge);
  });

  testWidgets('简略信息保留窗口尺寸，应用双击切换，结束任务只作用于示例实例', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    final original = d.tasks.boundsFor(d.session.workArea);
    await d.click(d.key('tasks-compact'));
    expect(d.table, findsNothing);
    expect(d.tasks.boundsFor(d.session.workArea).width, 354);
    await d.click(d.key('quick-explorer'));
    await d.save('tasks-compact');
    await d.click(d.primary);
    expect(d.session.running(.explorer), isEmpty);
    await d.click(d.key('quick-notepad'), twice: true);
    expect(d.tasks.minimized, isTrue);
    expect(d.session.running(.notepad).single.window.active, isTrue);
    d.tasks.activate();
    await d.settle();
    await d.click(d.key('tasks-compact'));
    expect(d.tasks.boundsFor(d.session.workArea), original);
    expect(d.table, findsOne);
  });

  testWidgets('打开文件所在位置选中实际程序文件，不重复启动或误指向系统目录', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    await d.command(DeskApp.edge, '打开文件所在的位置(O)');
    expect(d.session.running(.edge), hasLength(1));
    final model = (d.window.child as ExplorerApp).model;
    expect(model.folder.path, r'C:\Program Files\Microsoft\Edge\Application');
    expect(model.selected.single.name, 'msedge.exe');
    expect(model.selected.single.target, DeskApp.edge.name);
    expect(model.history, hasLength(1));
    await d.save('tasks-reveal-exe');
    for (final app in DeskApp.values.where((a) => a.shownInStart)) {
      expect(
        d.session.files.system.descendants.where((f) => f.name == app.process && f.target == app.name),
        hasLength(1),
      );
    }
  });

  testWidgets('进程右键进入特定 PID 详情，取消结束保护资料；自我关闭不留采样回调', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    final pid = d.session.running(.edge).single.pid;
    await d.click(d.row(DeskApp.edge), right: true);
    final command = d.commands.singleWhere((m) => m.title == '转到详细信息(D)');
    await d.save('tasks-context');
    await d.press(LogicalKeyboardKey.escape);
    command.onPressed!();
    await d.settle();
    expect(d.controller.currentRowKey, pid);
    expect(d.row(pid), findsOne);
    await d.click(d.primary);
    expect(find.byType(WinDialog), findsOne);
    await d.press(LogicalKeyboardKey.escape);
    expect(d.session.running(.edge), hasLength(1));
    await d.tab(.processes);
    await d.click(d.row(DeskApp.tasks));
    await d.click(d.primary);
    expect(d.tasks.closed, isTrue);
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
  });
}
