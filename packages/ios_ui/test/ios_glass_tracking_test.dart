import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {TextDirection direction = .ltr}) => MediaQuery(
    data: const .new(),
    child: Directionality(
      textDirection: direction,
      child: ComponentProvider(
        components: const CupertinoComponents(version: .ios26),
        child: Center(child: SizedBox(width: 326, child: child)),
      ),
    ),
  );

  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final glass = find.byWidgetPredicate((w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null);

  testWidgets('偏心起手每帧移动 3 像素，跨分段不能停住再跳，反向也应当帧跟手', (tester) async {
    await tester.pumpWidget(
      host(
        const CupertinoSegmentedControl<int>(
          value: 26,
          items: [
            .new(value: 18, child: 'iOS 18'),
            .new(value: 26, child: 'iOS 26'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final origin = tester.getCenter(label('iOS 26'));
    final drag = await tester.startGesture(origin.translate(22, 0));
    await tester.pumpAndSettle();
    final steps = <double>[];
    for (final dx in [-3.0, 3.0]) {
      for (var i = 0; i < 46; i++) {
        final x = tester.getCenter(glass).dx;
        await drag.moveBy(.new(dx, 0));
        await tester.pump(const .new(milliseconds: 8));
        steps.add((tester.getCenter(glass).dx - x) * dx.sign);
      }
    }
    await drag.cancel();
    await tester.pumpAndSettle();
    final sorted = [...steps]..sort();
    final report =
        '范围：${sorted.first} ~ ${sorted.last}，近似停住：${steps.where((v) => v.abs() < .1).length} / ${steps.length} 帧';
    expect(steps, everyElement(closeTo(3, .2)), reason: report);
  });

  testWidgets('轻按其他分段保留过渡，拖动接管后同一帧跟手，松手从末次显示位置吸附', (tester) async {
    await tester.pumpWidget(
      host(
        const CupertinoSegmentedControl<int>(
          value: 0,
          items: [
            .new(value: 0, child: 'Left'),
            .new(value: 1, child: 'Right'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(label('Left'));
    final b = tester.getCenter(label('Right'));
    final press = await tester.startGesture(b);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 30));
    expect(tester.getCenter(glass).dx, inExclusiveRange(a.dx, b.dx));
    await tester.pumpAndSettle();
    await press.moveBy(const .new(-32, 0));
    await tester.pump(const .new(milliseconds: 8));
    final lastX = tester.getCenter(glass).dx;
    expect(lastX, closeTo(b.dx - 32, .1));
    await press.up();
    await tester.pump();
    await tester.pump();
    expect(tester.getCenter(glass).dx, closeTo(lastX, .1));
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(tester.widget<Div>(label('Right')).selected, isTrue);
  });

  testWidgets('底栏从收藏滑向探索后拖出并停留，仍能在栏外横向改选，松手只提交最后一个标签', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      host(
        CupertinoTabBar(
          currentIndex: 2,
          items: const [
            .new(icon: null, label: 'Explore'),
            .new(icon: null, label: 'Map'),
            .new(icon: null, label: 'Saved'),
          ],
          onTap: calls.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Offset center(String name) => tester.getCenter(label(name));
    final drag = await tester.startGesture(center('Saved'));
    await drag.moveTo(center('Explore'));
    await tester.pumpAndSettle();
    await drag.moveTo(center('Explore').translate(0, -90));
    await tester.pumpAndSettle();
    await tester.pump(const .new(seconds: 1));
    expect(glass, findsOneWidget);
    expect(tester.getCenter(glass).dx, closeTo(center('Explore').dx, 1));
    await drag.moveTo(center('Map').translate(0, -180));
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, closeTo(center('Map').dx, 1));
    expect(calls, isEmpty);
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, [1]);
    expect(glass, findsNothing);
  });

  testWidgets('RTL 非等宽分段：宽度和中心一同连续变化，栏外取消、再按、两端阻尼与反向松手', (tester) async {
    final model = ValueNotifier<int?>(0);
    addTearDown(model.dispose);
    final calls = <int?>[];
    await tester.pumpWidget(
      host(
        CupertinoSegmentedControl<int>(
          block: false,
          followFinger: true,
          modelValue: model,
          onChanged: calls.add,
          items: const [
            .new(value: 0, child: 'A'),
            .new(value: 1, child: 'Longer'),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(label('A'));
    final b = tester.getCenter(label('Longer'));
    final drag = await tester.startGesture(a);
    await tester.pumpAndSettle();
    final width = tester.getSize(glass).width;
    final mid = Offset.lerp(a, b, .5)!;
    await drag.moveTo(mid.translate(0, 90));
    await tester.pump(const .new(milliseconds: 8));
    expect(tester.getCenter(glass).dx, closeTo(mid.dx, .01));
    final midWidth = tester.getSize(glass).width;
    expect(midWidth, greaterThan(width));
    await drag.moveTo(b.translate(-190, 90));
    await tester.pump(const .new(milliseconds: 8));
    expect(tester.getCenter(glass).dx, inInclusiveRange(b.dx - 9, b.dx));
    expect(tester.getSize(glass).width, closeTo(2 * midWidth - width, .01));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(model.value, 0);
    expect(calls, isEmpty);
    final again = await tester.startGesture(a);
    await again.moveTo(b.translate(0, -94));
    await again.up();
    await tester.pumpAndSettle();
    expect(calls, [1]);
    expect(model.value, 1);
  });

  testWidgets('禁用标签不能越界选中，关闭跟随后在栏外抬起也不切页', (tester) async {
    final calls = <int>[];
    for (final follow in [true, false]) {
      await tester.pumpWidget(
        host(
          CupertinoTabBar(
            followFinger: follow,
            items: const [
              .new(icon: null, label: 'A'),
              .new(icon: null, label: 'B'),
              .new(icon: null, label: 'C', enabled: false),
            ],
            onTap: calls.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(tester.getCenter(label('A')));
      await drag.moveTo(tester.getCenter(label('B')));
      await tester.pumpAndSettle();
      await drag.moveTo(tester.getCenter(label(follow ? 'C' : 'B')).translate(0, 96));
      await tester.pumpAndSettle();
      expect(glass, follow ? findsOneWidget : findsNothing);
      await drag.up();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    }
  });
}
