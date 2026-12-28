import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/tasks/app.dart';
import 'package:win_example/src/tasks/resources.dart';
import 'package:win_example/src/ui.dart' show FocusManager;
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final windows = TargetPlatformVariant({.windows});
  for (final resources in [false, true]) {
    final app = resources ? DeskApp.resources : DeskApp.tasks;
    testWidgets('${app.title}刷新时不收起二级菜单，更新速度命令仍指向当前窗口', (t) async {
      final d = DeskHarness(t, resources ? ResourcesApp.open : TasksApp.open);
      await d.mount();
      final window = d.session.launch(app);
      await d.settle();
      final monitor = resources ? (window.child as ResourcesApp).monitor : (window.child as TasksApp).monitor;
      final finder = find.byType(WinMenuBar);
      final state = t.state<MenuBarState>(finder);
      final before = t.widget<WinMenuBar>(finder);
      final title = resources ? '监视器(M)' : '查看(V)';
      await d.press(resources ? .keyM : .keyV, alt: true);
      expect(state.openedKey, title);
      await d.press(.keyU);
      final focus = FocusManager.instance.primaryFocus;
      final first = monitor.tick;
      await t.pump(const Duration(seconds: 2));
      await d.settle();
      expect(monitor.tick, greaterThan(first), reason: '打开菜单不能暂停监视器');
      expect(state.openedKey, title);
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(t.widget<WinMenuBar>(finder), same(before));
      await d.save('${app.name}-sampling-menu');

      await d.press(.keyP);
      expect(state.openedKey, isNull);
      final next = t.widget<WinMenuBar>(finder);
      final commands = next.items.singleWhere((m) => m.title == title).children;
      final speed = commands.singleWhere((m) => m.title == '更新速度(U)').children;
      expect(speed.singleWhere((m) => m.selected).title, '已暂停(P)');
      final stopped = monitor.tick;
      await t.pump(const Duration(seconds: 2));
      expect(monitor.tick, stopped);
      await d.press(.f5);
      expect(monitor.tick, stopped + 1);
    }, variant: windows);
  }
}
