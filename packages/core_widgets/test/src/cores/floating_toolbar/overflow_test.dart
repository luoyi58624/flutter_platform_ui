import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_finders.dart' show ElTextFinders;

final _more = find.byKey(const ValueKey('floating-toolbar-more'));
final _bar = find.byKey(const ValueKey('floating-toolbar-bar'));
final _panel = find.byKey(const ValueKey('floating-toolbar-overflow'));

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  late List<int> actions;
  late int outside;
  setUp(() {
    actions = [];
    outside = 0;
  });

  Future<void> scene(WidgetTester tester, {int count = 2, double top = 250, bool rtl = false, double inset = 0}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewInsets = FakeViewPadding(bottom: inset);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Stack(
              fit: .expand,
              children: [
                Div(event: Event(onTap: (_) => outside++)),
                Div(
                  style: Style(
                    alignment: .topRight,
                    padding: EdgeInsets.only(top: top, right: 24),
                  ),
                  child: Div(
                    style: const Style(maxWidth: 248),
                    child: FloatingToolbar(
                      items: [
                        MenuItem(title: 'Copy', onPressed: () => actions.add(-1)),
                        for (int i = 0; i < count; i++)
                          MenuItem(title: 'System action long $i', onPressed: () => actions.add(i)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('主栏居中缩小，面板从三点中心展开，收起中途可重新打开', (tester) async {
    await scene(tester, count: 16, inset: 96);
    final original = tester.getRect(_bar);
    final center = tester.getCenter(_more);
    await tester.tap(_more);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final openingBar = tester.getRect(_bar);
    final opening = tester.getRect(_panel);
    await tester.pumpAndSettle();
    final bar = tester.getRect(_bar);
    final panel = tester.getRect(_panel);
    expect(bar.width / original.width, closeTo(.9, .01));
    expect(bar.height / original.height, closeTo(.9, .01));
    expect((bar.center - original.center).distance, lessThan(1));
    expect(openingBar.width, inExclusiveRange(bar.width, original.width));
    final scale = opening.width / panel.width;
    expect(scale, inExclusiveRange(.18, .6));
    expect(opening.height / panel.height, closeTo(scale, .01));
    expect((opening.center - Rect.lerp(center & Size.zero, panel, scale)!.center).distance, lessThan(1));
    expect(panel.top, closeTo(32, 1));
    expect(panel.bottom, closeTo(536, 1));
    expect(_more.hitTestable(), findsNothing);
    final scrollable = find.descendant(of: _panel, matching: find.byType(Scrollable));
    double offset() => tester.state<ScrollableState>(scrollable).position.pixels;
    await tester.dragFrom(panel.center, const Offset(0, -156));
    await tester.pumpAndSettle();
    expect(offset(), greaterThan(0));
    expect(actions, isEmpty);
    await tester.tapAt(const Offset(28, 490));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_panel.hitTestable(), findsNothing);
    expect(outside, 0);
    expect(tester.getRect(_bar).width, inExclusiveRange(bar.width, original.width));
    final closing = tester.getRect(_panel);
    expect(closing.width / panel.width, inInclusiveRange(.7, .9));
    expect(_more.hitTestable(), findsOneWidget);
    await tester.tap(_more);
    await tester.pump();
    expect(tester.getRect(_panel).width, closeTo(closing.width, 1));
    await tester.pumpAndSettle();
    expect(offset(), 0);
    expect(tester.getRect(_panel), panel);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(tester.getRect(_bar), original);
    expect(actions, isEmpty);
  }, variant: android);

  testWidgets('更多操作展开后正文不重建，键盘升降仍限高并恢复原尺寸', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final host = MediaQuery(
      data: const MediaQueryData(size: Size(320, 640)),
      child: Center(
        child: SizedBox(
          width: 248,
          child: FloatingToolbar(
            items: List.generate(16, (i) => MenuItem(title: 'Menu action $i', onPressed: () => actions.add(i))),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(child: host),
      ),
    );
    await tester.tap(_more);
    await tester.pumpAndSettle();
    for (final height in [240.0, 180.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pumpAndSettle();
      expect(tester.getRect(_panel).bottom, closeTo(632 - height, 1));
    }
  }, variant: android);

  testWidgets('滑到三点松手展开，首尾留白参与滑选，取消和滑出不触发动作', (tester) async {
    await scene(tester);
    final opening = await tester.startGesture(tester.getCenter(find.elText('Copy')));
    await opening.moveTo(tester.getCenter(_more));
    await tester.pump();
    expect(_panel, findsNothing);
    await opening.up();
    await tester.pumpAndSettle();
    final rect = tester.getRect(_panel);
    final first = rect.topCenter + const Offset(0, 2), last = rect.bottomCenter - const Offset(0, 2);
    final exit = await tester.startGesture(first);
    await exit.moveTo(last);
    await exit.moveTo(rect.centerLeft - const Offset(10, 0));
    await exit.up();
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    final cancel = await tester.startGesture(first);
    await cancel.moveTo(last);
    await cancel.cancel();
    await tester.pumpAndSettle();
    expect(actions, isEmpty);
    final choose = await tester.startGesture(first);
    await choose.moveTo(last);
    await choose.up();
    await tester.pumpAndSettle();
    expect(actions, [1]);
    expect(_panel, findsNothing);
    await tester.tap(_more);
    await tester.pumpAndSettle();
    await tester.tapAt(first);
    await tester.pumpAndSettle();
    expect(actions, [1, 0]);
  }, variant: android);

  testWidgets('独立工具条嵌在弹窗内，连续两次点旁边才逐级收起', (tester) async {
    final parent = GlobalKey<PopupState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: Div(
            style: const Style(alignment: .center),
            event: Event(onTap: (_) => outside++),
            child: Popup(
              key: parent,
              dismissOn: const {.outsidePress},
              builder: (_) => Div(
                style: const Style(maxWidth: 180),
                child: FloatingToolbar(
                  items: List.generate(5, (i) => MenuItem(title: 'action $i', onPressed: () => actions.add(i))),
                ),
              ),
              child: const Div(style: Style(width: 60, height: 32)),
            ),
          ),
        ),
      ),
    );
    parent.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(_more);
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    await tester.tapAt(const Offset(32, 32));
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(_bar, findsOneWidget);
    expect(parent.currentState!.isOpen, isTrue);
    expect(outside, 0);
    await tester.tapAt(const Offset(32, 32));
    await tester.pumpAndSettle();
    expect(_bar, findsNothing);
    expect(parent.currentState!.isOpen, isFalse);
    expect(actions, isEmpty);
  }, variant: android);

  final placements = <(String, double, int, double Function(Rect, double))>[
    ('上方空间足够时覆盖主栏尾部', 250, 5, (bar, h) => bar.top + .8 * bar.height - h),
    ('上方空间不足时向下展开', 150, 5, (bar, _) => bar.bottom - .8 * bar.height),
    ('两侧单独放不下时跨主栏展开', 290, 8, (_, h) => 632 - h),
  ];
  for (final (name, top, count, expected) in placements) {
    testWidgets(name, (tester) async {
      final rtl = count == 8;
      await scene(tester, top: top, count: count, rtl: rtl);
      await tester.tap(_more);
      await tester.pumpAndSettle();
      final bar = tester.getRect(_bar), panel = tester.getRect(_panel);
      final height = count * 42.0 + 8;
      expect(panel.height, closeTo(height, 1));
      expect(panel.top, closeTo(expected(bar, height), 1));
      expect(panel.top, greaterThanOrEqualTo(32));
      expect(panel.bottom, lessThanOrEqualTo(633));
      expect(rtl ? panel.left : panel.right, closeTo(rtl ? bar.left.clamp(8, 312 - panel.width) : bar.right, 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
    }, variant: android);
  }
}
