import 'package:core_widgets/cores.dart' show Div, StopPropagation, TapEventDetails;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart' show Directionality, SizedBox;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('公开事件入口可独立声明点击，并在子视图边界阻止冒泡', (tester) async {
    final taps = <String>[];
    void onTap(TapEventDetails details) => taps.add('child:${details.tapCount}');
    final child = Div(
      event: Event(config: const EventConfig(), onTap: onTap),
      child: const SizedBox.expand(),
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          event: Event(onTap: (_) => taps.add('parent')),
          child: StopPropagation(child: child),
        ),
      ),
    );
    await tester.tap(find.byWidget(child));
    await tester.pumpAndSettle();
    expect(taps, ['child:1']);
  });
}
