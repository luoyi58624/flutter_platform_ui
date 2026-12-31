import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/examples/div/particles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('窄屏粒子预览默认暂停，三种画法在同一圆心切换', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(232, 452);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Center(child: ParticlesExample()),
      ),
    );
    final play = find.byKey(const .new('div-particle-playback'));
    final div = find.byKey(const .new('div-particle-0'));
    final box = find.byKey(const .new('sized-particle-0'));
    final canvas = find.byKey(const .new('canvas-particle-0'));

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Div && widget.child == '100 particles',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const .new('back')), findsNothing);
    final center = tester.getCenter(div);
    await tester.pump(const .new(milliseconds: 120));
    expect(tester.getCenter(div), center);

    await tester.tap(find.byKey(const .new('div-particle-mode-sizedBox')));
    await tester.pump();
    expect(tester.getCenter(box), center);
    await tester.tap(find.byKey(const .new('div-particle-mode-canvas')));
    await tester.pump();
    expect(tester.getCenter(canvas), center);

    final count = tester.widget<Slider<double>>(
      find.byKey(const .new('div-particle-count')),
    );
    count.onChanged!(120);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const .new('div-particle-field')),
        matching: find.byType(CustomPaint),
      ),
      findsNWidgets(120),
    );

    await tester.tap(play);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(tester.getCenter(canvas), isNot(center));
    await tester.tap(play);
    await tester.pumpAndSettle();
    final parked = tester.getCenter(canvas);
    await tester.pump(const .new(milliseconds: 120));
    expect(tester.getCenter(canvas), parked);
    expect(tester.takeException(), isNull);
  });
}
