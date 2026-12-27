import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('外层按钮按压缩放时，内层内容仍按设定周期旋转', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Button(
          style: Style().withTapScale(scale: 0.5),
          onTap: (_) {},
          child: LoadingWidget(duration: Duration(seconds: 1), child: SizedBox(width: 40, height: 20)),
        ),
      ),
    );
    final content = find.byType(SizedBox);
    final press = await tester.startGesture(tester.getCenter(content), kind: .mouse);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 250));
    // 40 像素的上边缩短一半，同时顺时针转过四分之一圈。
    expect(tester.getTopRight(content) - tester.getTopLeft(content), offsetMoreOrLessEquals(Offset(0, 20)));
    await press.up();
    await tester.pumpWidget(SizedBox());
  });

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

  testWidgets('减少动画保留静态加载内容且不排帧，设置变更后恢复', (tester) async {
    Widget host(bool reduce) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: const Center(child: LoadingWidget(child: SizedBox(width: 40, height: 20))),
    );
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(seconds: 1));
    final content = find.byType(SizedBox);
    expect(tester.getSize(content), const Size(40, 20));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(host(false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(tester.getTopRight(content) - tester.getTopLeft(content), offsetMoreOrLessEquals(const Offset(0, 40)));
    await tester.pumpWidget(host(true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
