import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  Widget host(Widget child, {IosVersion version = .ios26, TextDirection direction = .ltr, bool reduce = false}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: IosApp(
        home: Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: .new(disableAnimations: reduce),
            child: Center(child: SizedBox(width: 320, child: child)),
          ),
        ),
      ),
    );
  }

  final calls = <String>[];
  final sides = <IosSwipeSide?>[];
  setUp(() {
    calls.clear();
    sides.clear();
  });

  Widget row({
    IosSwipeActionsController? controller,
    bool full = false,
    bool disabled = false,
    bool blockDelete = false,
  }) => IosSwipeActions(
    controller: controller,
    allowsFullSwipe: full,
    disabled: disabled,
    onChanged: sides.add,
    leading: [.new(label: 'Read', onPressed: () => calls.add('read'))],
    trailing: [
      .new(label: 'Delete', isDestructive: true, onPressed: blockDelete ? null : () => calls.add('delete')),
      .new(label: 'Flag', onPressed: () => calls.add('flag')),
    ],
    child: ListTile(title: 'Mail', onTap: (_) => calls.add('mail')),
  );

  for (final version in IosVersion.values) {
    testWidgets('$version 短滑只是露出操作，滑过两个按钮时只执行松手处的命令', (tester) async {
      await tester.pumpWidget(host(row(), version: version));
      await tester.pumpAndSettle();
      final mail = find.byType(ListTile);
      final before = tester.getTopLeft(mail);
      await tester.drag(mail, const .new(-140, 0));
      await tester.pumpAndSettle();
      expect(sides, [IosSwipeSide.trailing]);
      expect(calls, isEmpty);
      expect(tester.getTopLeft(mail).dx, before.dx - 156);
      final finger = await tester.startGesture(tester.getCenter(label('Delete')));
      await finger.moveTo(tester.getCenter(label('Flag')));
      await finger.up();
      await tester.pumpAndSettle();
      expect(calls, ['flag']);
      expect(sides.last, isNull);
      expect(tester.getTopLeft(mail), before);
      await tester.tap(mail);
      expect(calls, ['flag', 'mail']);
    });
  }

  testWidgets('鼠标不能横拖列表露出或执行命令；控制器展开后仍能用鼠标点击', (tester) async {
    final controller = IosSwipeActionsController();
    await tester.pumpWidget(host(row(controller: controller, full: true)));
    await tester.pumpAndSettle();
    final mail = find.byType(ListTile);
    final before = tester.getTopLeft(mail);
    await tester.drag(mail, const .new(-265, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(sides, isEmpty);
    expect(calls, isEmpty);
    expect(tester.getTopLeft(mail), before);
    controller.open(.trailing);
    await tester.pumpAndSettle();
    final start = tester.getCenter(label('Delete'));
    await tester.dragFrom(start, tester.getCenter(label('Flag')) - start, kind: .mouse);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(label('Flag'), kind: .mouse);
    await tester.pumpAndSettle();
    expect(calls, ['flag']);
  });

  testWidgets('移除或禁用命令后保留的读屏动作不执行，卸载后也不回调', (tester) async {
    await tester.pumpWidget(host(row()));
    await tester.pumpAndSettle();
    final actions = tester
        .widgetList<Div>(find.byType(Div))
        .map((d) => d.semantics?.properties.customSemanticsActions)
        .nonNulls
        .single;
    final remove = actions.entries.singleWhere((item) => item.key.label == 'Delete').value;
    remove();
    expect(calls, ['delete']);
    calls.clear();
    await tester.pumpWidget(host(row(blockDelete: true)));
    remove();
    expect(calls, isEmpty);
    await tester.pumpWidget(host(row()));
    remove();
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    remove();
    expect(calls, isEmpty);
  });

  testWidgets('默认全滑也只展开；点正文先收起，点击行外和控制器都能关闭', (tester) async {
    final control = IosSwipeActionsController();
    expect(control.open(.leading), isFalse);
    await tester.pumpWidget(host(row(controller: control)));
    await tester.pumpAndSettle();
    final mail = find.byType(ListTile);
    await tester.drag(mail, const .new(-260, 0));
    await tester.pumpAndSettle();
    expect(control.side, IosSwipeSide.trailing);
    expect(calls, isEmpty);
    await tester.tapAt(tester.getTopLeft(find.byType(IosSwipeActions)).translate(60, 20));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(control.side, isNull);
    expect(control.open(.leading), isTrue);
    await tester.pumpAndSettle();
    expect(label('Read'), findsOneWidget);
    await tester.tapAt(const .new(10, 20));
    await tester.pumpAndSettle();
    expect(label('Read'), findsNothing);
    control.open(.trailing);
    await tester.pumpAndSettle();
    control.close();
    await tester.pumpAndSettle();
    expect(control.side, isNull);
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(control.open(.leading), isFalse);
  });

  testWidgets('全滑越过阈值后可以退回或取消，松手只执行边缘一项', (tester) async {
    await tester.pumpWidget(host(row(full: true)));
    await tester.pumpAndSettle();
    final mail = find.byType(ListTile);
    final center = tester.getCenter(mail);
    for (final cancel in [true, false]) {
      final finger = await tester.startGesture(center.translate(110, 0));
      await finger.moveBy(const .new(-236, 0));
      await tester.pump();
      expect(label('Delete'), findsOneWidget);
      expect(label('Flag'), findsNothing);
      if (cancel) {
        await finger.cancel();
      } else {
        await finger.moveBy(const .new(215, 0));
        await finger.up();
      }
      await tester.pumpAndSettle();
      expect(tester.getCenter(mail), center);
      expect(calls, isEmpty);
    }
    await tester.drag(mail, const .new(-244, 0));
    await tester.pumpAndSettle();
    expect(calls, ['delete']);
    expect(tester.getCenter(mail), center);
  });

  testWidgets('RTL 镜像，禁用第一项时不会改为执行第二项，动态禁用仍能点击正文', (tester) async {
    final control = IosSwipeActionsController();
    await tester.pumpWidget(host(row(controller: control, full: true, blockDelete: true), direction: .rtl));
    await tester.pumpAndSettle();
    final mail = find.byType(ListTile);
    await tester.drag(mail, const .new(250, 0));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(control.side, IosSwipeSide.trailing);
    expect(tester.getCenter(label('Delete')).dx, lessThan(tester.getCenter(label('Flag')).dx));
    await tester.tapAt(tester.getCenter(label('Delete')));
    expect(calls, isEmpty);
    await tester.pumpWidget(host(row(controller: control, disabled: true), direction: .rtl));
    await tester.pumpAndSettle();
    expect(control.open(.trailing), isFalse);
    expect(label('Delete'), findsNothing);
    await tester.tap(mail);
    expect(calls, ['mail']);
  });

  testWidgets('Alt 加方向键把焦点移入操作区，Escape 返回正文后仍能再次打开', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final control = IosSwipeActionsController();
    await tester.pumpWidget(
      host(
        IosSwipeActions(
          controller: control,
          trailing: [
            const .new(label: 'Disabled', onPressed: null),
            .new(label: 'Pin', onPressed: () => calls.add('pin')),
          ],
          child: Button(focusNode: focus, onTap: (_) => calls.add('mail'), child: 'Mail'),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    for (final activate in [false, true]) {
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(control.side, IosSwipeSide.trailing);
      await tester.sendKeyEvent(activate ? LogicalKeyboardKey.enter : LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(control.side, isNull);
    }
    expect(calls, ['pin']);
  });

  testWidgets('纵向拖动滚动列表，返回边缘从行内起手仍能弹出路由', (tester) async {
    final key = GlobalKey<ScrollState>();
    final nav = GlobalKey<NavigatorState>();
    Components.instance = const IosComponents(version: .ios18);
    await tester.pumpWidget(
      App(
        child: IosApp(
          navigatorKey: nav,
          home: const Div(child: 'Home'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    nav.currentState!.push(
      IosPageRoute<void>(
        builder: (_) => Scroll(key: key, children: [row(), const SizedBox(height: 1200)]),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListTile), const .new(2, -100));
    await tester.pumpAndSettle();
    expect(key.currentState!.offset, greaterThan(0));
    key.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.dragFrom(const .new(6, 112), const .new(515, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(nav.currentState!.canPop(), isTrue);
    await tester.dragFrom(const .new(6, 20), const .new(515, 0));
    await tester.pumpAndSettle();
    expect(sides, isEmpty);
    expect(calls, isEmpty);
    expect(label('Home'), findsOneWidget);
  });
}
