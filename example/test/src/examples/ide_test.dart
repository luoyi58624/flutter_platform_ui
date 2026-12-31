import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder part(String name) => find.byKey(ValueKey('ide-$name'));
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(1280, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label('IDE 面板'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    await tester.tap(part(name), kind: .mouse);
    await tester.pumpAndSettle();
  }

  testWidgets('同侧工具互换，左右和底部独立收起，终端始终贯穿工作区', (tester) async {
    await open(tester);
    final original = tester.getRect(part('bottom'));
    final center = tester.getRect(part('preview'));
    await tap(tester, 'toggle-all');
    expect(tester.getRect(part('preview')), Rect.fromLTRB(original.left, center.top, original.right, original.bottom));

    for (final (tool, title) in [('project', 'Project'), ('commit', 'Commit'), ('pulls', 'Pull Requests')]) {
      await tap(tester, 'tool-$tool');
      expect(label(title), findsOneWidget);
      expect(tester.getRect(part('preview')).left, center.left);
    }
    await tap(tester, 'tool-pulls');
    expect(part('left'), findsNothing);
    await tap(tester, 'tool-terminal');
    await tap(tester, 'tool-project');
    await tap(tester, 'tool-notifications');
    expect(tester.getRect(part('bottom')), original);
    expect(tester.getRect(part('preview')), center);
    await tap(tester, 'hide-bottom');
    for (final name in ['left', 'preview', 'right']) {
      expect(tester.getRect(part(name)).bottom, original.bottom);
    }
    await tap(tester, 'tool-notifications');
    expect(part('grip-right'), findsNothing);
    expect(tester.getRect(part('preview')).right, original.right);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  });

  testWidgets('三条边均零占位，透明热区恰好跨边各 2px，交点只归底部', (tester) async {
    await open(tester);
    Rect box(String name) => tester.getRect(part(name));
    final left = box('left'), right = box('right'), bottom = box('bottom'), center = box('preview');
    expect(left.right, center.left);
    expect(right.left, closeTo(center.right, .001));
    for (final rect in [left, center, right]) {
      expect(rect.bottom, bottom.top);
    }
    bool hit(String dock, Offset point) {
      final grip = tester.renderObject<RenderDiv>(part('grip-$dock'));
      return tester.hitTestOnBinding(point).path.any((entry) => identical(entry.target, grip));
    }

    for (final dock in ['left', 'right', 'bottom']) {
      final rect = box('grip-$dock');
      final grip = tester.renderObject<RenderDiv>(part('grip-$dock'));
      final horizontal = dock == 'bottom';
      expect(grip.committedResolvedStyle.box.bgColor, isNull);
      expect(grip.cursor, horizontal ? SystemMouseCursors.resizeUpDown : SystemMouseCursors.resizeLeftRight);
      expect(horizontal ? rect.height : rect.width, 4);
      final edge = switch (dock) {
        'left' => left.centerRight,
        'right' => right.centerLeft,
        _ => bottom.topCenter,
      };
      for (final d in [-2.1, -1.9, 1.9, 2.1]) {
        expect(hit(dock, edge + (horizontal ? Offset(0, d) : Offset(d, 0))), d.abs() < 2, reason: '$dock $d');
      }
    }
    expect(hit('left', left.bottomRight), isFalse);
    expect(hit('bottom', left.bottomRight), isTrue);
  });

  testWidgets('窄手柄按下即锁，拖出限幅仍高亮，松手后恢复落点光标', (tester) async {
    await open(tester);
    final grip = part('grip-left');
    final point = tester.getCenter(grip);
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final tracker = tester.binding.mouseTracker;
    Color? fill() => tester.renderObject<RenderDiv>(grip).committedResolvedStyle.box.bgColor;
    await mouse.addPointer(location: point);
    await tester.pump();
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.resizeLeftRight);
    expect(fill(), isNull);
    expect(part('grip-bottom').hitTestable(), findsOneWidget);
    await mouse.down(point);
    await tester.pump();
    // 未移动时 MouseTracker 可以保留上一次结果，直接验证新的命中已被阻止。
    expect(part('grip-bottom').hitTestable(), findsNothing);
    await mouse.moveTo(tester.getRect(part('grip-bottom')).centerRight - const Offset(20, 0));
    await tester.pump();
    // uncontrolled 表示不向系统写入新光标，保留手柄按下时的调宽光标。
    expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    expect(fill(), const Color(0xff3672df));
    expect(tester.getSize(grip).width, 4);
    await mouse.up();
    await tester.pump();
    expect(fill(), isNull);
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.resizeUpDown);
  });

  testWidgets('从边缘起拖越过手柄，尺寸跨切换保留，窄屏后恢复，取消回滚', (tester) async {
    await open(tester);
    for (final (dock, move) in <(String, Offset)>[
      ('left', const .new(50, 0)),
      ('right', const .new(-35, 0)),
      ('bottom', const .new(0, -40)),
    ]) {
      final before = tester.getSize(part(dock));
      final point = tester.getCenter(part('grip-$dock')) + const Offset(1.8, -1.8);
      final mouse = await tester.startGesture(point, kind: .mouse);
      await mouse.moveBy(move);
      await tester.pump();
      expect(tester.renderObject<RenderDiv>(part('grip-$dock')).committedResolvedStyle.box.bgColor, isNotNull);
      await mouse.up();
      await tester.pumpAndSettle();
      final after = tester.getSize(part(dock));
      expect(after.width - before.width, closeTo(move.dx.abs(), .001), reason: dock);
      expect(after.height - before.height, closeTo(move.dy.abs(), .001), reason: dock);
    }
    final preferred = tester.getRect(part('preview'));
    await tap(tester, 'hide-left');
    await tap(tester, 'tool-commit');
    expect(tester.getRect(part('preview')), preferred);
    final drag = await tester.startGesture(tester.getCenter(part('grip-left')), kind: .mouse);
    await drag.moveBy(const .new(1000, 0));
    await tester.pump();
    expect(tester.getSize(part('preview')).width, greaterThanOrEqualTo(247.99));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderDiv>(part('grip-left')).committedResolvedStyle.box.bgColor, isNull);
    expect(tester.getRect(part('preview')), preferred);
    tester.view.physicalSize = const .new(320, 640);
    await tester.pumpAndSettle();
    await tap(tester, 'tool-notifications');
    expect(label('Notifications'), findsOneWidget);
    expect(label('Commit'), findsNothing);
    await tap(tester, 'tool-notifications');
    expect(part('preview'), findsOneWidget);
    tester.view.physicalSize = const .new(1280, 800);
    await tester.pumpAndSettle();
    await tap(tester, 'tool-notifications');
    await tap(tester, 'tool-project');
    expect(tester.getRect(part('preview')), preferred);
  });
}
