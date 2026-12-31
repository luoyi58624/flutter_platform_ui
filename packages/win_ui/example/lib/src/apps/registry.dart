import '../controls/gallery.dart';
import '../desktop/session.dart';
import '../explorer/app.dart';
import '../host/explorer.dart';
import '../host/tasks.dart';
import '../projects/project_files.dart';
import '../settings/app.dart';
import '../tasks/app.dart';
import '../tasks/resources.dart';
import 'calculator.dart';
import 'calendar.dart';
import 'edge.dart';
import 'notepad.dart';
import 'photos.dart';
import 'run.dart';
import 'terminal.dart';

/// 桌面的唯一应用装配点。所有入口按枚举穷举，新增应用时编译器会提示补上窗口构造。
abstract final class Applications {
  static WindowContent build(DesktopSession session, AppInstance instance) => switch (instance.app) {
    .explorer when instance.machine != null => HostExplorer.open(instance),
    .tasks when instance.machine != null => HostTasks.open(instance),
    .explorer => ExplorerApp.open(session, instance),
    .settings => SettingsApp.open(session, instance),
    .tasks => TasksApp.open(session, instance),
    .resources => ResourcesApp.open(session, instance),
    .controls => ControlGallery.open(session, instance),
    .edge => EdgeApp.open(session, instance),
    .notepad => NotepadApp.open(session, instance),
    .calculator => CalculatorApp.open(session, instance),
    .calendar => CalendarApp.open(session, instance),
    .photos => PhotosApp.open(session, instance),
    .terminal => TerminalApp.open(session, instance),
    .run => RunApp.open(session, instance),
    .projects => WindowContent(
      child: ProjectFiles(
        changeVersion: (aero) => session.prefs.update((p) => p.win7 = aero),
        changeMode: (dark) => session.prefs.update((p) => p.dark = dark),
      ),
    ),
  };
}
