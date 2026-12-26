import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  testWidgets('气泡第一帧绘制就包含箭头，而不是下一帧才补上', (tester) async {
    final popup = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.center),
          child: Popup(
            key: popup,
            offset: const Offset(0, 12),
            builder: (_) => const base.PopupBubble(
              color: Color(0xff226688),
              radius: BorderRadius.all(Radius.circular(8)),
              child: Div(style: Style(width: 180, height: 80)),
            ),
            child: const Div(style: Style(width: 100, height: 40)),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pump();
    final paint = tester.widget<CustomPaint>(
      find.descendant(of: find.byType(base.PopupBubble), matching: find.byType(CustomPaint)),
    );
    // 检查首帧真正交给绘制层的数据，而不是第二次 pump 后的 State。
    final painter = paint.painter as dynamic;
    expect(painter.geometry, isNotNull);
    expect(painter.geometry, popup.currentState!.geometry);
    expect(tester.takeException(), isNull);
  });
}
