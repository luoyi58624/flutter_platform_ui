import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final calls = <int>[];
  final samples = <Offset?>[];
  setUp(() {
    calls.clear();
    samples.clear();
  });

  Widget bar({
    Axis? follow = .horizontal,
    bool disabled = false,
    bool rtl = false,
    bool local = false,
    bool direct = false,
  }) {
    final vertical = follow == Axis.vertical;
    final row = TouchActionScope(
      followAxis: follow,
      allowMouseDrag: true,
      onPositionChanged: samples.add,
      child: Padding(
        padding: const .all(12),
        child: Flex(
          direction: vertical ? .vertical : .horizontal,
          mainAxisSize: .min,
          spacing: 8,
          children: [
            for (final (i, extent) in [55.0, 109.0, 62.0].indexed)
              TouchAction(
                key: ValueKey(i),
                enabled: !disabled || i != 1,
                requireDirectHit: direct && i == 1,
                child: Div(
                  disabled: disabled && i == 1,
                  style: .new(
                    width: vertical ? 58 : extent,
                    height: vertical ? extent : 42,
                    onTap: const .new(opacity: .5),
                  ),
                  event: .new(onTap: (_) => calls.add(i)),
                ),
              ),
          ],
        ),
      ),
    );
    final tree = Directionality(
      textDirection: rtl ? .rtl : .ltr,
      child: Center(child: row),
    );
    return local ? EventEngin.root(child: tree) : tree;
  }

  Finder item(int i) => find.byKey(ValueKey(i));
  bool pressed(WidgetTester t, int i) {
    return t.element<DivElement>(find.descendant(of: item(i), matching: find.byType(Div))).pressed;
  }

  for (final local in [false, true]) {
    testWidgets('独立事件根 $local：从首项直接移出再横向滑动，实际坐标与投影命令彼此独立', (tester) async {
      await tester.pumpWidget(bar(local: local));
      Offset center(int i) => tester.getCenter(item(i));
      final start = center(0);
      final drag = await tester.startGesture(start);
      await drag.moveTo(start.translate(0, -80));
      expect(pressed(tester, 0), isTrue);
      final outside = center(1).translate(35, -115);
      await drag.moveTo(outside);
      expect(samples.last, outside);
      expect(pressed(tester, 0), isFalse);
      expect(pressed(tester, 1), isTrue);
      expect(calls, isEmpty);
      await drag.up();
      expect(pressed(tester, 1), isFalse);
      expect(samples.last, isNull);
      expect(calls, [1]);
      await tester.tapAt(center(0));
      expect(calls, [1, 0]);
    });
  }

  testWidgets('同组中必须命中的命令禁止投影激活，也不回落到相邻命令', (tester) async {
    await tester.pumpWidget(bar(direct: true));
    Offset at(int i) => tester.getCenter(item(i));
    for (final inside in [false, true]) {
      final drag = await tester.startGesture(at(0));
      await drag.moveTo(at(1));
      expect(pressed(tester, 1), isTrue);
      await drag.moveTo(at(1).translate(0, -90));
      expect(pressed(tester, 1), isFalse);
      if (inside) await drag.moveTo(at(1));
      await drag.up();
      expect(calls, inside ? [1] : isEmpty);
    }
    final drag = await tester.startGesture(at(1));
    await drag.moveTo(at(2).translate(0, 90));
    await drag.up();
    expect(calls, [1, 2]);
  });

  testWidgets('按实测宽度选项，RTL 越过首尾仍选物理边缘；鼠标可从栏外滑回', (tester) async {
    await tester.pumpWidget(bar(rtl: true));
    final a = tester.getCenter(item(0));
    final b = tester.getCenter(item(1));
    expect(a.dx, greaterThan(b.dx));
    final first = await tester.startGesture(a, kind: .mouse);
    await first.moveTo(b.translate(-184, 100));
    expect(pressed(tester, 2), isTrue);
    await first.moveTo(b.translate(22, 0));
    await first.up();
    final next = await tester.startGesture(b);
    await next.moveTo(a.translate(187, -90));
    await next.up();
    expect(calls, [1, 0]);
  });

  testWidgets('纵向跟随在栏外松开时激活最后预览项，系统取消和禁用目标绝不执行', (tester) async {
    await tester.pumpWidget(bar(follow: .vertical, disabled: true));
    Offset center(int i) => tester.getCenter(item(i));
    final first = await tester.startGesture(center(0));
    await first.moveTo(center(2).translate(190, 0));
    expect(pressed(tester, 2), isTrue);
    await first.moveTo(center(1).translate(190, 0));
    expect(pressed(tester, 2), isFalse);
    await first.up();
    final second = await tester.startGesture(center(2));
    await second.moveTo(center(0).translate(-110, 0));
    await second.cancel();
    expect(calls, isEmpty);
    final last = await tester.startGesture(center(0));
    await last.moveTo(center(2).translate(200, 15));
    await last.up();
    expect(calls, [2]);
  });

  testWidgets('默认模式移出后松手不激活，跟随模式也不能从空隙起手或保留已禁用项', (tester) async {
    await tester.pumpWidget(bar(follow: null));
    final a = tester.getCenter(item(0));
    final b = tester.getCenter(item(1));
    final strict = await tester.startGesture(a);
    await strict.moveTo(b);
    await strict.moveTo(b.translate(0, 72));
    await strict.up();
    await tester.pumpWidget(bar());
    final padding = tester.getTopLeft(find.byType(TouchActionScope)).translate(4, 4);
    final outside = await tester.startGesture(padding);
    await outside.moveTo(a);
    await outside.up();
    final disabled = await tester.startGesture(a);
    await disabled.moveTo(b.translate(0, 160));
    await tester.pumpWidget(bar(disabled: true));
    await disabled.up();
    expect(calls, isEmpty);
    expect(samples.last, isNull);
  });

  testWidgets('只在同组按下，手指掠过另一组也不串栏；移出后静止松手仍可重选自己', (tester) async {
    final other = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Column(
          mainAxisAlignment: .center,
          children: [
            bar(),
            TouchActionScope(
              followAxis: .horizontal,
              child: TouchAction(
                key: const ValueKey('another'),
                child: Div(
                  style: const .new(width: 260, height: 55),
                  event: .new(onTap: (_) => other.add(1)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final a = tester.getCenter(item(0));
    final b = tester.getCenter(item(1));
    final y = tester.getCenter(find.byKey(const ValueKey('another'))).dy;
    for (final column in [a.dx, b.dx]) {
      final drag = await tester.startGesture(a);
      await drag.moveTo(.new(column, y));
      await tester.pump(const .new(seconds: 1));
      await drag.up();
    }
    expect(calls, [0, 1]);
    expect(other, isEmpty);
  });

  testWidgets('初始从禁用项按下不能滑选；组被移除后未松开的指针不会误提交', (tester) async {
    await tester.pumpWidget(bar(disabled: true));
    final a = tester.getCenter(item(0));
    final b = tester.getCenter(item(1));
    final disabled = await tester.startGesture(b);
    await disabled.moveTo(a);
    await disabled.up();
    expect(samples, isEmpty);
    final drag = await tester.startGesture(a);
    await drag.moveTo(tester.getCenter(item(2)).translate(0, -95));
    await tester.pumpWidget(const SizedBox.shrink());
    await drag.up();
    expect(calls, isEmpty);
  });
}
