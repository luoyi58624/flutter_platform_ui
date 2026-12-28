import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/app.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/settings/model.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/labels.dart';

class SettingsDesk extends DeskHarness {
  SettingsDesk(WidgetTester t, {bool dark = false}) : super(t, _build, dark: dark);
  static WindowContent _build(DesktopSession session, AppInstance instance) =>
      instance.app == .settings ? SettingsApp.open(session, instance) : WindowContent(child: Text(instance.app.title));
  late WinWindow settings;
  SettingsModel get model => t.widget<SettingsApp>(find.byType(SettingsApp)).model;
  Finder get field => find.byType(WinSearchBox<SettingPage>);
  Finder group(SettingGroup group) => find.byKey(ValueKey(group));
  Finder get header => key('settings-title');
  Finder get nav => find.byType(WinNavigationView<SettingPage>);
  Finder item(SettingPage page) => find.byKey(ValueKey(page));
  Finder link(String label) => find.byWidgetPredicate((w) => w is WinHyperlink && w.label == label);
  Finder command(String label) => find.byWidgetPredicate((w) => w is WinButton && w.child == label);
  Finder navItem(SettingPage page) => find.descendant(of: nav, matching: DeskLabels.text(page.title)).last;
  Finder choice(Object value) =>
      find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value == value);

  Future<void> setup({
    SettingPage? page,
    Size size = const Size(1280, 768),
    double scale = 1,
    bool maximized = false,
  }) async {
    await mount(size: size, scale: scale);
    settings = session.launch(.settings, page: page?.name);
    if (maximized) settings.maximize();
    await settle();
  }

  Future<void> go(SettingPage page) async {
    session.launch(.settings, page: page.name);
    await settle();
    expect(model.page, page);
    expect(t.widget<Text>(header).data, page.title);
  }

  Future<void> reveal(Finder finder) async {
    await ScrollScope.reveal(t.element(finder));
    await settle();
  }

  Future<void> hit(Finder finder) async {
    if (finder.hitTestable().evaluate().isEmpty) await reveal(finder);
    await click(finder);
  }

  Future<void> choose(String id, Object value) async {
    await hit(key(id));
    final option = choice(value).hitTestable();
    expect(option, findsOne);
    await click(option);
  }
}
