import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/core.dart';
import 'package:base_ui/src/cores/selection/core/host.dart';
import 'package:base_ui/src/cores/selection/core/session.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _Backend extends Fake implements SelectionBackend {
  @override
  final bindingIdentity = Object();
  @override
  final attached = true;
  @override
  final enabled = true;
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
  testWidgets('桌面选区共用 ElMenu，执行后关闭，取消后旧命令失效', (tester) async {
    final session = _Session();
    addTearDown(session.dispose);
    final events = <String>[];
    await tester.pumpWidget(
      ElComponentProvider(
        components: const ElComponents(),
        child: WidgetsApp(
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
              child: ElView(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    session.open(1);
    await tester.pumpAndSettle();
    final menu = tester.widget<ElMenu>(find.byType(ElMenu));
    expect(menu.style, ElMenuStyle.defaultDesktopStyle);
    expect(menu.items.map((e) => e.title), ['Cut', 'Copy', 'Select all']);
    expect(menu.items.first.disabled, isTrue);
    expect(menu.items[1].shortcut, ElShortcut.copy);
    expect(find.byWidgetPredicate((w) => w is ElView && w.child == 'Ctrl+C'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is ElText && w.data == 'Copy'));
    await tester.pumpAndSettle();
    expect(events, ['open', 'copy', 'close']);
    expect(find.byType(ElMenu), findsNothing);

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
    expect(find.byType(ElMenu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
