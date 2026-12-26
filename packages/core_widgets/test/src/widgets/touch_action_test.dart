import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget actions(List<int> calls) => Directionality(
    textDirection: .ltr,
    child: Center(
      child: TouchActionScope(
        child: Row(
          mainAxisSize: .min,
          children: [
            for (var i = 0; i < 3; i++)
              TouchAction(
                key: ValueKey(i),
                enabled: i != 2,
                child: Div(
                  style: const Style(width: 64, height: 44),
                  event: Event(onTap: (_) => calls.add(i)),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  testWidgets('同组滑选只在松手时执行当前项一次', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(actions(calls));
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(0))));
    await gesture.moveTo(tester.getCenter(find.byKey(const ValueKey(1))));
    expect(calls, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, [1]);
  });

  testWidgets('滑到禁用项松手或取消手势都不执行此前选中的操作', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(actions(calls));
    Offset center(int i) => tester.getCenter(find.byKey(ValueKey(i)));
    final first = await tester.startGesture(center(0));
    await first.moveTo(center(1));
    await first.moveTo(center(2));
    await first.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    final second = await tester.startGesture(center(0));
    await second.moveTo(center(1));
    await second.cancel();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });
}
