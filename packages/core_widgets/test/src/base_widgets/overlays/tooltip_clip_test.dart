import 'package:core_widgets/base_widgets.dart' show Tooltip;
import 'package:core_widgets/cores.dart' show Popup, PopupState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widgets.dart' as flutter show ClipRect, ColoredBox, ListView, Listener, SingleChildScrollView;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const target = SizedBox(width: 48, height: 40);
  const panel = flutter.ColoredBox(color: Color(0xff24689c), child: SizedBox(width: 60, height: 24));

  // Sliver 的缓存行从 finder 遍历中消失，不等于其 OverlayPortal 面板也停止命中。
  bool hits(WidgetTester tester, RenderBox box) {
    final center = box.localToGlobal(box.size.center(Offset.zero));
    return tester.hitTestOnBinding(center).path.any((entry) => entry.target == box);
  }

  for (final (name, clip, outer, hide) in [
    ('裁剪视口', Clip.hardEdge, false, true),
    ('不裁剪视口', Clip.none, false, false),
    ('视口不裁剪但外层裁剪', Clip.none, true, true),
  ]) {
    testWidgets('$name：仅目标完全裁出时暂停提示命中与焦点，返回不重建、不抢焦', (tester) async {
      final key = GlobalKey<PopupState>();
      final controller = ScrollController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      var builds = 0;
      var taps = 0;
      final view = flutter.SingleChildScrollView(
        controller: controller,
        clipBehavior: clip,
        child: Column(
          children: [
            SizedBox(height: 18),
            Tooltip(
              popupKey: key,
              triggers: {},
              transition: null,
              message: Builder(
                builder: (_) {
                  builds++;
                  return Focus(
                    focusNode: focus,
                    child: flutter.Listener(onPointerDown: (_) => taps++, child: panel),
                  );
                },
              ),
              child: target,
            ),
            SizedBox(height: 1200),
          ],
        ),
      );
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: SizedBox(width: 170, height: 122, child: outer ? flutter.ClipRect(child: view) : view),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      final box = tester.renderObject<RenderBox>(find.byWidget(panel));
      focus.requestFocus();
      await tester.pump();
      controller.jumpTo(57);
      await tester.pump();
      expect(hits(tester, box), isTrue, reason: '目标仍露出 1px，气泡本身允许跨出滚动区');
      expect(focus.hasPrimaryFocus, isTrue);

      controller.jumpTo(58);
      await tester.pump();
      expect(key.currentState!.isOpen, isTrue);
      expect(hits(tester, box), !hide);
      expect(focus.canRequestFocus, !hide);
      expect(focus.hasPrimaryFocus, !hide);
      await tester.tapAt(box.localToGlobal(box.size.center(Offset.zero)));
      expect(taps, hide ? 0 : 1);

      controller.jumpTo(0);
      await tester.pump();
      expect(hits(tester, box), isTrue);
      expect(focus.canRequestFocus, isTrue);
      if (hide) expect(focus.hasPrimaryFocus, isFalse);
      expect(builds, 1);
    }, variant: TargetPlatformVariant.only(.windows));
  }

  for (final keepAlive in [false, true]) {
    testWidgets('列表离屏缓存、保活与销毁后不留幽灵气泡，KeepAlive=$keepAlive', (tester) async {
      final key = GlobalKey<PopupState>();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: SizedBox(
              width: 180,
              height: 144,
              child: flutter.ListView.builder(
                controller: controller,
                itemExtent: 52,
                itemCount: 32,
                scrollCacheExtent: ScrollCacheExtent.pixels(200),
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: false,
                addSemanticIndexes: false,
                itemBuilder: (_, i) => i != 1
                    ? SizedBox()
                    : KeepAlive(
                        keepAlive: keepAlive,
                        child: Center(
                          child: Tooltip(popupKey: key, triggers: {}, transition: null, message: panel, child: target),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
      final original = key.currentState!..open();
      await tester.pumpAndSettle();
      final box = tester.renderObject<RenderBox>(find.byWidget(panel));
      expect(hits(tester, box), isTrue);
      controller.jumpTo(142);
      await tester.pump();
      expect(key.currentState, same(original));
      expect(hits(tester, box), isFalse);
      controller.jumpTo(850);
      await tester.pump();
      if (keepAlive) {
        expect(original.geometry!.anchorRect.isFinite, isTrue);
        expect(original.geometry!.panelRect.isFinite, isTrue);
        expect(hits(tester, box), isFalse);
      } else {
        expect(key.currentState, isNull);
      }

      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(key.currentState!.isOpen, keepAlive);
      if (keepAlive) {
        expect(hits(tester, box), isTrue);
      } else {
        expect(find.byWidget(panel), findsNothing);
      }
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(.windows));
  }

  testWidgets('普通 Popup 和自定义定位不应用提示的局部裁剪策略', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    for (final custom in [false, true]) {
      final key = GlobalKey<PopupState>();
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: SizedBox(
              width: 170,
              height: 122,
              child: flutter.SingleChildScrollView(
                controller: controller,
                child: Column(
                  children: [
                    Popup(
                      key: key,
                      positionBuilder: custom ? (_, _) => Offset(40, 60) : null,
                      builder: (_) => panel,
                      child: target,
                    ),
                    SizedBox(height: 1200),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      final initial = key.currentState!.geometry!.panelRect;
      controller.jumpTo(96);
      await tester.pump();
      final box = tester.renderObject<RenderBox>(find.byWidget(panel));
      expect(hits(tester, box), isTrue);
      expect(key.currentState!.geometry!.panelRect, custom ? initial : initial.shift(Offset(0, -96)));
      controller.jumpTo(0);
    }
  });
}
