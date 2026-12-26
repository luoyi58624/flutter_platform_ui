import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('独立右键菜单不预设动画，兄弟菜单各自持有过渡', (tester) async {
    final slide = PopupTransition.slide();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (_, _) => Overlay.wrap(
          child: Row(
            children: [
              ContextMenu(transition: slide, child: const Div()),
              ContextMenu(child: const Div()),
            ],
          ),
        ),
      ),
    );
    expect(tester.widgetList<Popup>(find.byType(Popup)).map((w) => w.transition), [slide, null]);
  });
}
