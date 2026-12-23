import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

const _panel = ValueKey('panel');

/// 目标位于列表顶部 100 处，滚动列表即可移动目标。
Widget _scrollHost(ScrollController controller, GlobalKey<ElPopupState> popup, WidgetBuilder builder) => ElTestApp(
  home: ElScroll(
    controller: controller,
    children: [
      const ElView(style: ElStyle(height: 100)),
      ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ElPopup(
          key: popup,
          builder: builder,
          child: const ElView(style: ElStyle(width: 120, height: 28)),
        ),
      ),
      const ElView(style: ElStyle(height: 1000)),
    ],
  ),
);

void main() {
  testWidgets('父级重建时沿用同一个 builder 也刷新内容', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var height = 40.0;
    Widget builder(BuildContext _) => ElView(
      key: _panel,
      style: ElStyle(width: 80, height: height),
    );
    await tester.pumpWidget(_scrollHost(controller, popup, builder));
    popup.currentState!.open();
    await tester.pump();
    controller.jumpTo(30);
    await tester.pump();
    expect(tester.getSize(find.byKey(_panel)), const Size(80, 40));

    height = 60;
    await tester.pumpWidget(_scrollHost(controller, popup, builder));
    expect(tester.getSize(find.byKey(_panel)), const Size(80, 60));
  });

  testWidgets('浮层内部独立刷新尺寸时同帧重新测量，几何与实际渲染一致', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    final size = ValueNotifier(const Size(80, 40));
    addTearDown(size.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.center),
          child: ElPopup(
            key: popup,
            builder: (_) => ValueListenableBuilder<Size>(
              valueListenable: size,
              builder: (_, value, _) => ElView(
                key: _panel,
                style: ElStyle(width: value.width, height: value.height),
              ),
            ),
            child: const ElView(style: ElStyle(width: 100, height: 40)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    for (final next in [const Size(180, 100), const Size(260, 320), const Size(80, 40)]) {
      size.value = next;
      await tester.pump();
      expect(tester.getSize(find.byKey(_panel)), next);
      expect(popup.currentState!.geometry!.panelRect, tester.getRect(find.byKey(_panel)));
      final geometry = popup.currentState!.geometry;
      await tester.pump();
      expect(popup.currentState!.geometry, geometry);
    }
    expect(tester.takeException(), isNull);
  });
}
