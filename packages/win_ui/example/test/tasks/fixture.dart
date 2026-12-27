import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/tasks/app.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_example/src/tasks/model.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';

/// 通过桌面会话真正启动窗口，不给任务管理器注入静态进程图。
class TaskFixture extends DeskHarness {
  TaskFixture(WidgetTester tester, {bool dark = false}) : super(tester, _build, dark: dark);
  static WindowContent _build(DesktopSession session, AppInstance app) => switch (app.app) {
    .tasks => TasksApp.open(session, app),
    .explorer => ExplorerApp.open(session, app),
    _ => WindowContent(child: Center(child: Text(app.app.title))),
  };
  late WinWindow tasks;
  TaskMonitor get model => (tasks.child as TasksApp).monitor;
  Finder get primary => key('tasks-primary');
  Finder row(Object id) => key('task-row-${id is Enum ? id.name : id}');
  Finder expand(Object id) => key('task-expand-${id is Enum ? id.name : id}');
  Finder get table => find.descendant(of: find.byType(TasksApp), matching: find.byType(WinDetailsView));
  TableController get controller => t.widget<WinDetailsView>(table).controller;
  Future<void> tab(TaskPage page) => click(key('tab-${page.name}'));
  Future<void> command(Object id, String title) async {
    await click(row(id), right: true);
    final choice = commands.singleWhere((item) => item.title == title);
    expect(choice.disabled, isFalse);
    await press(LogicalKeyboardKey.escape);
    choice.onPressed!();
    await settle();
  }

  MenuItem menu(String name) => t
      .widget<WinMenuBar>(find.descendant(of: find.byType(TasksApp), matching: find.byType(WinMenuBar)))
      .items
      .singleWhere((m) => m.title == name);
  List<MenuItem> get commands => t
      .widgetList<WinContextMenu>(find.byType(WinContextMenu))
      .singleWhere((w) => w.popupKey?.currentState?.isOpen == true)
      .getItems!();
  Future<void> setup({
    TaskPage page = TaskPage.processes,
    bool running = false,
    Size size = const Size(1280, 768),
    double scale = 1,
  }) async {
    await mount(size: size, scale: scale);
    if (running) {
      session.launch(.explorer, file: session.files.documents).minimize();
      session.launch(.explorer, file: session.files.downloads, newWindow: true).minimize();
      session.launch(.edge).minimize();
      session.launch(.notepad).minimize();
    }
    tasks = session.launch(.tasks, page: page.name);
    if (running) tasks.setBounds(const Rect.fromLTWH(195, 55, 889, 617));
    await settle();
  }
}
