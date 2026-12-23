import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('转满一圈后继续匀速旋转，暂停和恢复保留角度', (tester) async {
    Future<void> show(bool enabled) => tester.pumpWidget(
      Center(
        child: LoadingWidget(enabled: enabled, child: SizedBox(width: 40, height: 20)),
      ),
    );
    final content = find.byType(SizedBox);
    Offset topEdge() => tester.getTopRight(content) - tester.getTopLeft(content);

    await show(true);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 2500));
    expect(topEdge(), offsetMoreOrLessEquals(Offset(0, 40)));
    expect(tester.getSize(content), Size(40, 20));

    await show(false);
    await tester.pump(Duration(seconds: 1));
    expect(topEdge(), offsetMoreOrLessEquals(Offset(0, 40)));

    await show(true);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 500));
    expect(topEdge(), offsetMoreOrLessEquals(Offset(-40, 0)));
    await tester.pumpWidget(SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('旋转中将时长设为零或负数会恢复原角度并停止请求帧', (tester) async {
    Future<void> show(Duration duration) => tester.pumpWidget(
      Center(
        child: LoadingWidget(duration: duration, child: SizedBox(width: 40, height: 20)),
      ),
    );
    final content = find.byType(SizedBox);
    await show(Duration(seconds: 1));
    await tester.pump();
    await tester.pump(Duration(milliseconds: 250));
    expect(tester.hasRunningAnimations, isTrue);
    for (final duration in [Duration.zero, Duration(milliseconds: -1)]) {
      await show(duration);
      expect(tester.getTopRight(content) - tester.getTopLeft(content), offsetMoreOrLessEquals(Offset(40, 0)));
      expect(tester.hasRunningAnimations, isFalse);
    }
  });
}
