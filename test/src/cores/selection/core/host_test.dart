import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart' show MaterialMenuStyle;

import '../../../../support/ui.dart';
import '../support/selection.dart' show withSelectionProbe;

class _Backend extends Fake implements SelectionBackend {
  @override
  final bindingIdentity = Object();
  @override
  final attached = true;
  @override
  final enabled = true;
  @override
  final supportsCaret = false;
  @override
  final endpointsListenable = ValueNotifier<SelectionEndpointsInfo?>(null);
}

class _Session extends SelectionSession {
  _Session() : super(_Backend(), policy: SelectionSessionPolicy());

  @override
  final ValueNotifier<SelectionMenuRequest?> menuRequestListenable = ValueNotifier(null);

  void open(int id) {
    menuRequestListenable.value = SelectionMenuRequest(id: id, globalPosition: Offset(80, 60));
  }

  @override
  void dispose() {
    menuRequestListenable.dispose();
    super.dispose();
  }
}

void main() {
  testWidgets('桌面选区共用 Menu，执行后关闭，取消后旧命令失效', (tester) async {
    final session = _Session();
    addTearDown(session.dispose);
    final events = <String>[];
    await tester.pumpWidget(
      withSelectionProbe(
        const SelectionStyleProbe(),
        WidgetsApp(
          color: Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(
            child: SelectionHost(
              session: session,
              handleColor: Color(0xff303030),
              actions: ({required toolbar}) => SelectionActions(
                cut: () => events.add('cut'),
                canCut: false,
                copy: () => events.add('copy'),
                selectAll: () => events.add('all'),
              ),
              onContextMenuChanged: (open) => events.add(open ? 'open' : 'close'),
              child: Div(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    session.open(1);
    await tester.pumpAndSettle();
    final menu = tester.widget<Menu>(find.byType(Menu));
    expect(menu.style, MaterialMenuStyle.desktop);
    expect(menu.items.map((e) => e.title), ['Cut', 'Copy', 'Select all']);
    expect(menu.items.first.disabled, isTrue);
    expect(menu.items[1].shortcut, Shortcut.copy);
    expect(find.byWidgetPredicate((w) => w is Div && w.child == 'Ctrl+C'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is Text && w.data == 'Copy'));
    await tester.pumpAndSettle();
    expect(events, ['open', 'copy', 'close']);
    expect(find.byType(Menu), findsNothing);

    session.open(2);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(session.contextMenuOpen, isFalse);
    session.open(3);
    await tester.pumpAndSettle();
    menu.items[1].onPressed!();
    expect(events, ['open', 'copy', 'close', 'open', 'close', 'open']);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    expect(session.contextMenuOpen, isTrue);
    expect(events, isNot(contains('cut')));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(events.sublist(6), ['all', 'close']);
    expect(find.byType(Menu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
