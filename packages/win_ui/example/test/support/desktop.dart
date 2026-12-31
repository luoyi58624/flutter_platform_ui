import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/app.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/host/machine.dart';
import 'package:win_example/src/ui.dart';

import 'evidence.dart';

/// 在真实桌面、窗口管理器和 Navigator 上运行应用。按键、指针事件经由 Flutter 分发。
class DeskHarness {
  DeskHarness(
    this.t,
    WindowContent Function(DesktopSession, AppInstance) build, {
    bool dark = false,
    MachineSource? machine,
    bool useHost = false,
  }) : session = DesktopSession(
         buildContent: build,
         dark: dark,
         machine: machine,
         useHost: useHost,
         clock: () => DateTime(2026, 12, 15, 15, 26, 43),
       );

  final WidgetTester t;
  final DesktopSession session;
  late final GlobalKey root;
  WinWindow get window => session.windows.active!;
  Finder key(String id) => find.byKey(ValueKey(id));
  Finder button(String label) => find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == label);

  Future<void> mount({Size size = const Size(1280, 768), double scale = 1}) async {
    addTearDown(session.dispose);
    await Evidence.desktopAssets(t);
    root = await Evidence.mount(t, DesktopApp(session: session), size, scale: scale);
  }

  Future<void> settle() async {
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> click(Finder f, {bool twice = false, bool right = false}) async {
    final point = t.getCenter(f);
    await t.tapAt(point, kind: PointerDeviceKind.mouse, buttons: right ? kSecondaryButton : kPrimaryButton);
    if (twice) {
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(point, kind: PointerDeviceKind.mouse);
    }
    await settle();
  }

  Future<void> press(LogicalKeyboardKey key, {bool ctrl = false, bool shift = false, bool alt = false}) async {
    final modifiers = [
      if (ctrl) LogicalKeyboardKey.controlLeft,
      if (alt) LogicalKeyboardKey.altLeft,
      if (shift) LogicalKeyboardKey.shiftLeft,
    ];
    for (final mod in modifiers) {
      await t.sendKeyDownEvent(mod);
    }
    await t.sendKeyEvent(key);
    for (final mod in modifiers.reversed) {
      await t.sendKeyUpEvent(mod);
    }
    await settle();
  }

  Future<void> type(String text, {bool enter = false}) async {
    expect(t.testTextInput.hasAnyClients, isTrue);
    t.testTextInput.enterText(text);
    await settle();
    if (enter) await press(LogicalKeyboardKey.enter);
  }

  Future<void> save(String name) => Evidence.save(t, root, name);
}
