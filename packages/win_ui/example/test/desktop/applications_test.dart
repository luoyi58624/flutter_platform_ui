import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/main.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/app.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/projects/project_files.dart';
import 'package:win_example/src/settings/app.dart';
import 'package:win_example/src/tasks/app.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('正式入口不使用占位窗口：开始进入设置、任务栏打开资源管理器、快捷键查看任务，整个会话离树', (t) async {
    await Evidence.desktopAssets(t);
    final root = await Evidence.mount(t, const WindowsExample(), const Size(1280, 736));
    final session = t.widget<DesktopApp>(find.byType(DesktopApp)).session;
    Future<void> click(String id) async {
      await t.tap(find.byKey(ValueKey(id)), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    expect(session.windows.windows, isEmpty);
    await click('start');
    await click('start-settings');
    expect(session.panel.value, ShellPanel.none);
    expect(find.byType(SettingsApp), findsOneWidget);
    await click('task-explorer');
    final explorer = t.widget<ExplorerApp>(find.byType(ExplorerApp));
    expect(explorer.model.files, session.files);
    await t.sendKeyDownEvent(.controlLeft);
    await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(.escape);
    await t.sendKeyUpEvent(.shiftLeft);
    await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
    expect(find.byType(TasksApp), findsOneWidget);
    expect(session.instances.map((i) => i.app), containsAll([DeskApp.settings, DeskApp.explorer, DeskApp.tasks]));
    await Evidence.save(t, root, 'entry-tasks');
    await click('show-desktop');
    expect(session.instances.every((i) => i.window.minimized), true);
    await click('show-desktop');
    expect(session.windows.active, session.running(.tasks).single.window);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(t.takeException(), isNull);
  });

  for (final apps in [
    [DeskApp.explorer, DeskApp.settings, DeskApp.tasks, DeskApp.projects],
    [DeskApp.edge, DeskApp.notepad, DeskApp.photos, DeskApp.terminal],
    [DeskApp.calendar, DeskApp.calculator, DeskApp.run],
  ]) {
    testWidgets('应用表连续启动关闭：${apps.map((a) => a.title).join('、')}', (t) async {
      final d = DeskHarness(t, Applications.build, dark: true);
      await d.mount(size: const Size(1100, 702));
      for (final app in apps) {
        final w = d.session.launch(app);
        await d.settle();
        expect(w.active, isTrue, reason: app.title);
        expect(w.title, isNotEmpty, reason: app.title);
        expect(find.byType(w.child.runtimeType), findsOneWidget, reason: app.title);
        if (app == .projects) {
          expect(find.byType(ProjectFiles), findsOneWidget);
          expect(find.byKey(const Key('win10')), findsNothing);
          await d.save('entry-projects');
        }
        expect(w.close(), true);
        await d.settle();
        expect(d.session.instances, isEmpty);
      }
    });
  }

  testWidgets('文档到命令提示符再打开记事本：跨应用传递文件身份，回到地址栏仍可寻址', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final s = d.session;
    s.openEntry(s.files.documents);
    await d.settle();
    await d.press(.keyL, ctrl: true);
    await d.type('cmd', enter: true);
    await d.type('echo Desk > 桌面联动.txt', enter: true);
    final file = s.files.resolve(r'文档\桌面联动.txt')!;
    await d.type('start 桌面联动.txt', enter: true);
    expect(s.running(.notepad).single.file, same(file));
    expect(find.byType(WinTextEditor), findsOneWidget);
    expect(s.running(.explorer).single.file, s.files.documents);
    await d.save('entry-linked');
    d.window.close();
    await d.settle();
    await d.type('exit', enter: true);
    await d.press(.keyL, ctrl: true);
    await d.type('下载', enter: true);
    expect(s.instances.single.file, s.files.downloads);
  });
}
