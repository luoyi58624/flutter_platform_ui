import 'package:core_widgets/base_widgets.dart' show Slider, SliderState, App;
import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  const outside = Offset(30, 30);

  Future<void> mount(WidgetTester tester, Widget slider) => tester.pumpWidget(
    App(
      child: EventEngin.root(
        child: ElTestApp(
          home: Center(child: SizedBox(width: 220, child: slider)),
        ),
      ),
    ),
  );

  testWidgets('独立根：滑块外的第二指立即取消拖动预览，原指松手不再提交', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final changes = <double>[];
    await mount(
      tester,
      Slider<double>(key: key, value: 10, relativeDrag: true, commitOnEnd: true, onChanged: changes.add),
    );
    final slider = key.currentState!;
    final drag = await tester.startGesture(tester.getCenter(find.byKey(key)));
    await drag.moveBy(const Offset(25, 0));
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(slider.previewValue, greaterThan(10));
    expect(slider.changing, isTrue);

    final second = await tester.startGesture(outside);
    expect(slider.changing, isFalse);
    expect(slider.previewValue, 10);
    await drag.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(slider.value, 10);
    expect(changes, isEmpty);
  });

  testWidgets('独立根：鼠标在滑块外按下收起键盘焦点环，不移除主焦点', (tester) async {
    final key = GlobalKey<SliderState<List<double>>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await mount(tester, Slider<List<double>>.range(key: key, focusNode: focus, value: const [20, 60]));
    FocusUtil.requestFocus(focus, reason: .keyboard);
    await tester.pumpAndSettle();
    expect(key.currentState!.isThumbFocused(0), isTrue);
    await tester.tapAt(outside, kind: .mouse);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(key.currentState!.isThumbFocused(0), isFalse);
  });
}
