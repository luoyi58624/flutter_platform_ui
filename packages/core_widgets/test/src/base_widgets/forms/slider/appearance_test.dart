import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  testWidgets('同一控制键从 RTL 横向切到竖向并替换焦点，重建不重入', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page(bool vertical) => ElTestApp(
      home: Directionality(
        textDirection: vertical ? .ltr : .rtl,
        child: Center(
          child: SizedBox(
            width: vertical ? 48 : 240,
            height: vertical ? 240 : null,
            child: Slider<double>(
              key: key,
              focusNode: vertical ? null : focus,
              orientation: vertical ? .vertical : .horizontal,
              value: vertical ? 0 : 3,
              max: vertical ? 100 : 8,
              step: vertical ? null : 1,
              builder: (context, _) => SliderStyle(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(key.currentState!.value, 0);
  });
  testWidgets('外观可读取端点提示并控制定位曲线，显示插值不回写模型', (tester) async {
    final model = ValueNotifier(0.0);
    addTearDown(model.dispose);
    final key = GlobalKey<SliderState<double>>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 220,
            child: Slider<double>(
              key: key,
              modelValue: model,
              valueLabelDisplay: .on,
              valueLabelFormat: (value, _) => '${value.toInt()}元',
              builder: (_, _) => SliderStyle(settleCurve: Curves.linear),
            ),
          ),
        ),
      ),
    );
    expect(key.currentState!.showValueLabel(0), isTrue);
    expect(key.currentState!.valueText(0), '0元');
    expect(() => key.currentState!.showValueLabel(1), throwsRangeError);
    final thumb = find.byKey(ValueKey('slider-thumb-0'));
    final start = tester.getCenter(thumb);
    model.value = 100;
    await tester.pump();
    await tester.pump(Duration(milliseconds: 60));
    expect(tester.getCenter(thumb).dx, closeTo(start.dx + 100, .01));
    expect(model.value, 100);
    expect(key.currentState!.valueText(0), '100元');
    await tester.pumpAndSettle();
  });
}
