import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:example/src/examples/win/windows/index.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

import '../../../../../../packages/core_widgets/test/testing.dart' show RenderDivTestAccess;

void main() {
  late WinWindowController controller;
  setUp(() => controller = WinWindowController());
  tearDown(() => controller.dispose());

  WinWindow open(String id, [Widget child = const Div()]) => controller.open(
    id: id,
    title: id,
    icon: const Div(style: Style(width: 16)),
    child: child,
  );

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: WinWindowManager(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<TestGesture> begin(WidgetTester tester, String target) async {
    final gesture = await tester.startGesture(tester.getCenter(key(target)), kind: PointerDeviceKind.mouse);
    await tester.pump();
    return gesture;
  }

  testWidgets('连续拖动 16 个窗口中的前台窗口，业务子树不构建或布局，命中跟随位移', (tester) async {
    var builds = 0;
    var taps = 0;
    var notifications = 0;
    for (var i = 0; i < 16; i++) {
      open(
        '$i',
        Builder(
          builder: (context) {
            builds++;
            return Div(
              key: ValueKey('body-$i'),
              event: Event(onTap: (_) => taps++),
              style: const Style(bgColor: Color(0xffffffff)),
            );
          },
        ),
      );
    }
    await mount(tester);
    final front = controller.active!;
    final before = front.bounds;
    final count = builds;
    final bodies = [for (var i = 0; i < 16; i++) tester.renderObject<RenderDiv>(key('body-$i'))];
    final layouts = [for (final body in bodies) body.debugLayoutCount];
    controller.addListener(() => notifications++);
    final pointer = await begin(tester, 'title-15');
    final start = tester.getCenter(key('title-15'));
    for (var i = 1; i <= 120; i++) {
      await pointer.moveTo(start - Offset(i * .75, i * .5));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await pointer.up();
    await tester.pumpAndSettle();
    expect(front.bounds, before.shift(const Offset(-90, -60)));
    expect(tester.getRect(key('window-15')), front.bounds);
    expect(notifications, 0);
    expect(builds, count);
    expect([for (final body in bodies) body.debugLayoutCount], layouts);
    await tester.tapAt(front.bounds.topLeft + const Offset(12, 56));
    expect(taps, 1);
    expect(controller.active, front);
  });

  testWidgets('窗口点击置顶，任务顺序稳定，最小化和显示桌面保留状态', (tester) async {
    final a = open('a');
    final b = open('b');
    await mount(tester);
    final content = tester.element(key('window-a'));
    expect(controller.active, b);
    await tester.tapAt(a.bounds.topLeft + const Offset(10, 16));
    await tester.pumpAndSettle();
    expect(controller.active, a);
    expect(controller.windows.toList(), [a, b]);
    expect(tester.element(key('window-a')), same(content));
    await tester.tapAt(a.bounds.center);
    await tester.pumpAndSettle();
    expect(controller.active, a);
    b.minimize();
    controller.toggleDesktop();
    await tester.pumpAndSettle();
    expect(controller.active, isNull);
    expect(key('window-a'), findsNothing);
    controller.toggleDesktop();
    await tester.pumpAndSettle();
    expect(b.minimized, isTrue);
    expect(tester.element(key('window-a')), same(content));
    expect(open('b'), same(b));
    await tester.pumpAndSettle();
    expect(controller.active, b);
    b.close();
    await tester.pumpAndSettle();
    expect(controller.active, a);
    expect(controller['b'], isNull);
  });

  testWidgets('从八个方向调整尺寸，保持对边不动，限制最小尺寸与工作区边界', (tester) async {
    final window = open('a');
    await mount(tester);
    final initial = window.bounds;
    for (final edge in ['top', 'bottom', 'left', 'right', 'topLeft', 'topRight', 'bottomLeft', 'bottomRight']) {
      window.setBounds(initial);
      await tester.pump();
      final handle = await begin(tester, 'resize-a-$edge');
      await handle.moveBy(const Offset(12, 16));
      await tester.pump();
      await handle.up();
      await tester.pumpAndSettle();
      final side = edge.toLowerCase();
      final expected = Rect.fromLTRB(
        initial.left + (side.contains('left') ? 12 : 0),
        initial.top + (side.contains('top') ? 16 : 0),
        initial.right + (side.contains('right') ? 12 : 0),
        initial.bottom + (side.contains('bottom') ? 16 : 0),
      );
      expect(tester.getRect(key('window-a')), expected, reason: edge);
    }
    final corner = await begin(tester, 'resize-a-bottomRight');
    await corner.moveBy(const Offset(-500, -300));
    await tester.pump();
    expect(window.bounds.size, const Size(220, 120));
    await corner.moveTo(const Offset(1100, 900));
    await tester.pump();
    expect(window.bounds.bottomRight, const Offset(800, 600));
    await corner.up();
  });

  testWidgets('拖至边缘半屏、四角分屏和顶部最大化，双击和取消拖动还原', (tester) async {
    final w = open('a');
    await mount(tester);
    for (final (point, placement, rect) in [
      (const Offset(1, 250), WinPlacement.left, const Rect.fromLTWH(0, 0, 400, 600)),
      (const Offset(799, 598), WinPlacement.bottomRight, const Rect.fromLTWH(400, 300, 400, 300)),
      (const Offset(400, 1), WinPlacement.maximized, const Rect.fromLTWH(0, 0, 800, 600)),
    ]) {
      final g = await begin(tester, 'title-a');
      await g.moveTo(point);
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(w.placement, placement);
      expect(tester.getRect(key('window-a')), rect);
    }
    final g = await begin(tester, 'title-a');
    await g.moveBy(const Offset(30, 80));
    await tester.pump();
    expect(w.placement, WinPlacement.floating);
    await g.cancel();
    await tester.pumpAndSettle();
    expect(w.maximized, isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(key('title-a'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(key('title-a'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(w.placement, WinPlacement.floating);
    expect(w.bounds.size, const Size(540, 350));
  });

  testWidgets('调整前台尺寸只重排前台内容，工作区改变时重新计算吸附位置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    open('a', const Div(key: ValueKey('first')));
    final b = open('b', const Div(key: ValueKey('second')));
    await mount(tester);
    final first = tester.renderObject<RenderDiv>(key('first'));
    final second = tester.renderObject<RenderDiv>(key('second'));
    final before = first.debugLayoutCount;
    final other = second.debugLayoutCount;
    b.setBounds(const Rect.fromLTWH(100, 100, 420, 280));
    await tester.pump();
    expect(first.debugLayoutCount, before);
    expect(second.debugLayoutCount, greaterThan(other));
    b.place(.right);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(700, 500);
    await tester.pumpAndSettle();
    expect(tester.getRect(key('window-b')), const Rect.fromLTWH(350, 0, 350, 500));
    tester.view.physicalSize = const Size(300, 500);
    await tester.pumpAndSettle();
    expect(b.bounds, const Rect.fromLTWH(80, 0, 220, 500));
    tester.view.physicalSize = const Size(700, 500);
    await tester.pumpAndSettle();
    expect(b.bounds, const Rect.fromLTWH(350, 0, 350, 500));
    b.place(.floating);
    await tester.pumpAndSettle();
    expect(b.bounds, const Rect.fromLTWH(100, 100, 420, 280));
  });

  testWidgets('最大化遮挡后暂停底层动画，恢复前台后找回上次焦点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final a = open(
      'a',
      Focus(
        focusNode: node,
        child: const Div(key: ValueKey('field')),
      ),
    );
    await mount(tester);
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    final b = open('b');
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    expect(TickerMode.valuesOf(tester.element(key('field'))).enabled, isTrue);
    b.toggleMaximize();
    await tester.pumpAndSettle();
    expect(key('field'), findsNothing);
    expect(
      TickerMode.valuesOf(tester.element(find.byKey(const ValueKey('field'), skipOffstage: false))).enabled,
      isFalse,
    );
    b.minimize();
    await tester.pumpAndSettle();
    expect(controller.active, a);
    expect(node.hasPrimaryFocus, isTrue);
  });
}
