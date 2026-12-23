import 'package:base_ui/base_ui.dart' show ElBreakpoint, ElBreakpointContextExt, ElBreakpointData, ElStyle, ElView;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/div/render/view.dart' show ElRenderView;

class _SecondaryFlutterView extends TestFlutterView {
  _SecondaryFlutterView({
    required super.view,
    required super.platformDispatcher,
    required super.display,
    required this.viewId,
  });

  @override
  final int viewId;
}

void main() {
  for (final reverse in [false, true]) {
    testWidgets('各 FlutterView 独立计算窗口断点，反向挂载：$reverse', (tester) async {
      final firstView = tester.view;
      firstView.devicePixelRatio = 2;
      firstView.physicalSize = const Size(800, 1800);
      final secondView = _SecondaryFlutterView(
        view: firstView,
        platformDispatcher: tester.platformDispatcher,
        display: TestDisplay(tester.platformDispatcher, firstView.display),
        viewId: firstView.viewId + 1,
      );
      secondView.devicePixelRatio = 1;
      secondView.physicalSize = const Size(1000, 900);
      expect(firstView.physicalSize.width / firstView.devicePixelRatio, 400);
      expect(secondView.physicalSize.width / secondView.devicePixelRatio, 1000);
      addTearDown(() {
        secondView.resetPhysicalSize();
        secondView.resetDevicePixelRatio();
        firstView.resetPhysicalSize();
        firstView.resetDevicePixelRatio();
      });

      const base = Color(0xff000000);
      const narrow = Color(0xff00ff00);
      const style = ElStyle(
        bgColor: base,
        sm: ElStyle(bgColor: narrow),
      );
      final firstKey = GlobalKey();
      final firstLocalKey = GlobalKey();
      final secondKey = GlobalKey();
      final secondLocalKey = GlobalKey();
      final observedSm = <Key, bool>{};

      Widget body(Key rootKey, Key localKey) => Directionality(
        textDirection: .ltr,
        child: ElBreakpoint(
          child: ElView(
            key: rootKey,
            style: style,
            child: ElBreakpoint(
              data: const ElBreakpointData(sm: 600),
              child: ElView(
                key: localKey,
                style: style,
                child: Builder(
                  builder: (context) {
                    observedSm[localKey] = context.sm;
                    return const SizedBox(width: 80, height: 40);
                  },
                ),
              ),
            ),
          ),
        ),
      );

      void expectSm(Key rootKey, Key localKey, bool expected) {
        for (final key in [rootKey, localKey]) {
          final render = tester.renderObject<ElRenderView>(find.byKey(key));
          expect(render.committedResolvedStyle.box.bgColor, expected ? narrow : base);
        }
        expect(observedSm[localKey], expected);
      }

      final views = [
        View(key: ValueKey(firstView.viewId), view: firstView, child: body(firstKey, firstLocalKey)),
        View(key: ValueKey(secondView.viewId), view: secondView, child: body(secondKey, secondLocalKey)),
      ];
      await tester.pumpWidget(ViewCollection(views: reverse ? views.reversed.toList() : views), wrapWithView: false);
      await tester.pump();
      // 两个 View 的逻辑宽度分别为 800 / 2 = 400、1000 / 1 = 1000。
      expectSm(firstKey, firstLocalKey, true);
      expectSm(secondKey, secondLocalKey, false);

      // 只放大第一个窗口：它越过上界，第二个窗口仍不命中。
      firstView.physicalSize = const Size(1600, 1800);
      await tester.pump();
      await tester.pump();
      expectSm(firstKey, firstLocalKey, false);
      expectSm(secondKey, secondLocalKey, false);

      // 只缩小第二个窗口：不得改变第一个窗口的断点。
      secondView.physicalSize = const Size(500, 900);
      await tester.pump();
      await tester.pump();
      expectSm(firstKey, firstLocalKey, false);
      expectSm(secondKey, secondLocalKey, true);

      // 同一物理宽度改变 dpr，仍按该 View 自己的逻辑宽度判断。
      firstView.devicePixelRatio = 4;
      await tester.pump();
      await tester.pump();
      expectSm(firstKey, firstLocalKey, true);
      expectSm(secondKey, secondLocalKey, true);

      // 移除先挂载的 View，另一棵子树保留并继续响应自己的窗口变化。
      final remainingView = reverse ? firstView : secondView;
      final remainingKey = reverse ? firstKey : secondKey;
      final remainingLocalKey = reverse ? firstLocalKey : secondLocalKey;
      final remainingElement = tester.element(find.byKey(remainingKey));
      await tester.pumpWidget(ViewCollection(views: [reverse ? views.first : views.last]), wrapWithView: false);
      await tester.pump();
      expect(tester.element(find.byKey(remainingKey)), same(remainingElement));
      expectSm(remainingKey, remainingLocalKey, true);
      remainingView.physicalSize = Size(900 * remainingView.devicePixelRatio, 900 * remainingView.devicePixelRatio);
      await tester.pump();
      await tester.pump();
      expectSm(remainingKey, remainingLocalKey, false);
      expect(tester.takeException(), isNull);
    });
  }
}
