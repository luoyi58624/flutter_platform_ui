import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/ripple_frame.dart';

void main() {
  const hostStyle = Style(bgColor: .new(0xffeeeeee));
  final scene = RippleFrame.host;
  final snapshot = RippleFrame.capture;

  // 避开图标、滑块与轨道，在圆内四个象限与外接方形四角分别取样。
  void checkCircle(RippleFrame before, RippleFrame frame, Offset center, {Matcher? tint}) {
    for (final x in [-1.0, 1.0]) {
      for (final y in [-1.0, 1.0]) {
        final inside = center + Offset(x * 12, y * 12);
        final corner = center + Offset(x * 18, y * 18);
        expect(before.difference(frame, corner), 0, reason: '圆外角 $corner 不应染色');
        expect(before.difference(frame, inside), tint ?? greaterThanOrEqualTo(20), reason: '圆内 $inside 的着色变化');
      }
    }
  }

  const label = '点击标签';
  for (final control in [
    const Checkbox<bool>.toggle(label: label, style: hostStyle),
    const Radio<bool>.toggle(label: label, style: hostStyle),
  ]) {
    testWidgets('${control.runtimeType} 长按标签只在标记中心绘制圆波纹，松开后淡出', (tester) async {
      await tester.pumpWidget(scene(control));
      final center = tester.getCenter(find.byWidgetPredicate((w) => w is Div && w.child is IconData));
      final text = tester.getCenter(find.byWidgetPredicate((w) => w is Div && w.child == label));
      final before = await snapshot(tester);
      final press = await tester.startGesture(text);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      final held = await snapshot(tester);
      checkCircle(before, held, center);
      expect(held.difference(before, text), isZero);
      await press.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      checkCircle(before, await snapshot(tester), center, tint: isZero);
    });
  }

  testWidgets('Switch 波纹越过两端热区，释放后跟随滑块，取消时原位淡出', (tester) async {
    await tester.pumpWidget(
      scene(
        const Switch(
          style: .new(
            bgColor: .new(0xffeeeeee),
            vars: {Tokens.switchControl: SwitchThemeData(thumbStyle: .new(boxShadow: []))},
          ),
        ),
      ),
    );
    final thumb = find.byType(CompositedTransformTarget);
    final start = tester.getCenter(thumb);
    final before = await snapshot(tester);
    final press = await tester.startGesture(start);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    final held = await snapshot(tester);
    checkCircle(before, held, start);
    final outside = start - const Offset(20, 0);
    expect(outside.dx, lessThan(tester.getTopLeft(find.byType(Switch)).dx));
    expect(before.difference(held, outside), greaterThan(20), reason: '滑块外侧仍在圆内，不能被宿主裁掉');
    expect(before.difference(held, start - const Offset(23, 0)), isZero);

    await press.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final middle = tester.getCenter(thumb);
    expect(middle.dx - start.dx, closeTo(11.3, .2));
    checkCircle(before, await snapshot(tester), middle, tint: greaterThanOrEqualTo(3));
    await tester.pump(const Duration(milliseconds: 240));
    final end = tester.getCenter(thumb);
    expect(end.dx, start.dx + 24);
    final settled = await snapshot(tester);
    checkCircle(before, settled, end, tint: isZero);
    expect(settled.difference(before, outside), isZero);

    final second = await tester.startGesture(end);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    final right = await snapshot(tester);
    checkCircle(settled, right, end);
    final beyond = end + const Offset(20, 0);
    expect(beyond.dx, greaterThan(tester.getTopRight(find.byType(Switch)).dx));
    expect(settled.difference(right, beyond), greaterThan(20), reason: '右侧不能被热区裁掉');
    expect(settled.difference(right, end + const Offset(23, 0)), isZero);
    await second.cancel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final canceled = await snapshot(tester);
    expect(tester.getCenter(thumb), end);
    checkCircle(settled, canceled, end, tint: isZero);
    expect(canceled.difference(settled, beyond), isZero);
  });
}
