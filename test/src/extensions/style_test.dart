import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('重复设置旋转只更新原位置，保留其他动画且不修改原样式', () {
    final fade = Animation(
      keyframes: {0: Style(opacity: 0.2), 100: Style(opacity: 1)},
      animationDuration: Duration(seconds: 1),
    );
    final original = Style(width: 40, animation: [fade]);
    final rotating = original.withLoading();
    final paused = rotating.withLoading(enabled: false, duration: Duration(milliseconds: 800));

    expect(original.animation, [fade]);
    expect(rotating.animation!.last.animationPlayState, isFalse);
    expect(paused.width, 40);
    expect(paused.animation, hasLength(2));
    expect(paused.animation!.first, same(fade));
    final rotation = paused.animation!.last;
    expect(rotation.keyframes, same(rotating.animation!.last.keyframes));
    expect(rotation.animationPlayState, isTrue);
    expect(rotation.animationDuration, Duration(milliseconds: 800));
  });

  test('按压淡化和缩放可按任意顺序组合，保留显式过渡', () {
    final scale = Transition.field(.transform, Duration(milliseconds: 300));
    final base = Style(transition: [Transition.all(), scale]);
    for (final style in [base.withTapFade().withTapScale(), base.withTapScale().withTapFade()]) {
      final tap = style.onTap!;
      expect(tap.opacity, 0.2);
      expect(tap.transform, Transform.scale(0.95));
      expect(tap.transition!.lastWhere((item) => item.covers(.opacity)).duration, Duration.zero);
      expect(style.transition!.lastWhere((item) => item.covers(.opacity)).duration, Duration(milliseconds: 200));
      expect(tap.transition!.lastWhere((item) => item.covers(.transform)), same(scale));
    }
  });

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
}
