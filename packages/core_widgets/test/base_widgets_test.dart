import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('没有主题提供者，两份实例样式和点击各自独立', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Form(
          model: {},
          child: Row(
            children: [
              Button(style: Style(width: 80), onTap: (_) => taps++, child: 'A'),
              Button(style: Style(width: 120), disabled: true, onTap: (_) => taps++, child: 'B'),
            ],
          ),
        ),
      ),
    );
    final buttons = find.byType(Button);
    expect(tester.getSize(buttons.first).width, 80);
    expect(tester.getSize(buttons.last).width, 120);
    await tester.tap(buttons.first);
    await tester.tap(buttons.last, warnIfMissed: false);
    expect(taps, 1);
  });
}
