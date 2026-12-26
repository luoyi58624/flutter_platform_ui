import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

const _panel = ValueKey('panel');

/// 目标位于列表顶部 100 处，滚动列表即可移动目标。
Widget _scrollHost(ScrollController controller, GlobalKey<PopupState> popup, WidgetBuilder builder) => ElTestApp(
  home: Scroll(
    controller: controller,
    children: [
      const Div(style: Style(height: 100)),
      Div(
        style: Style(alignment: Alignment.topLeft),
        child: Popup(
          key: popup,
          builder: builder,
          child: const Div(style: Style(width: 120, height: 28)),
        ),
      ),
      const Div(style: Style(height: 1000)),
    ],
  ),
);

void main() {
  testWidgets('父级重建时沿用同一个 builder 也刷新内容', (tester) async {
    final popup = GlobalKey<PopupState>();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var height = 40.0;
    Widget builder(BuildContext _) => Div(
      key: _panel,
      style: Style(width: 80, height: height),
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
    final popup = GlobalKey<PopupState>();
    final size = ValueNotifier(const Size(80, 40));
    addTearDown(size.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: popup,
            builder: (_) => ValueListenableBuilder<Size>(
              valueListenable: size,
              builder: (_, value, _) => Div(
                key: _panel,
                style: Style(width: value.width, height: value.height),
              ),
            ),
            child: const Div(style: Style(width: 100, height: 40)),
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
