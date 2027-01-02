import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {TextDirection direction = .ltr, bool reduce = false}) {
    Components.instance = const IosComponents(version: .ios26);
    return MediaQuery(
      data: .new(disableAnimations: reduce),
      child: Directionality(
        textDirection: direction,
        child: App(
          child: Center(child: SizedBox(width: 326, child: child)),
        ),
      ),
    );
  }

  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final glass = find.byWidgetPredicate((w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null);

  testWidgets('底栏直接按下另一项，轻微指尖抖动不中断起跳，落下回弹时仍未提交', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      host(
        BottomTabBar(
          selectedIndex: 0,
          children: const [
            .new(icon: null, label: 'Explore'),
            .new(icon: null, label: 'Map'),
            .new(icon: null, label: 'Saved'),
          ],
          onChanged: calls.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.getCenter(label('Explore'));
    final end = tester.getCenter(label('Saved'));
    final press = await tester.startGesture(end);
    await press.moveBy(const .new(-1, 1));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 24));
    final early = tester.getCenter(glass);
    final span = end.dx - start.dx;
    expect(early.dx, inExclusiveRange(start.dx, start.dx + span * .10));
    await press.moveBy(const .new(1, -1));
    await tester.pump(const .new(milliseconds: 40));
    expect((tester.getCenter(glass).dx - start.dx) / span, inExclusiveRange(.17, .26));
    expect(tester.getCenter(glass).dy, lessThan(start.dy - 1));
    await tester.pump(const .new(milliseconds: 100));
    expect((tester.getCenter(glass).dx - start.dx) / span, inExclusiveRange(.62, .73));
    await tester.pump(const .new(milliseconds: 296));
    expect(tester.getCenter(glass).dx, inExclusiveRange(end.dx, end.dx + 2));
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, closeTo(end.dx, .1));
    expect(tester.getCenter(glass).dy, closeTo(end.dy, .1));
    expect(calls, isEmpty);
    await press.up();
    await tester.pumpAndSettle();
    expect(calls, [2]);
    expect(glass, findsNothing);
  });

  testWidgets('一帧内轻点页签，松手切页但玻璃继续从原标签跳向新标签', (tester) async {
    final calls = <int?>[];
    final model = ValueNotifier<int?>(1);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Tabs<int>(
          modelValue: model,
          onChanged: calls.add,
          tabs: const [
            .new(value: 0, label: 'A'),
            .new(value: 1, label: 'B'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(label('A'));
    final b = tester.getCenter(label('B'));
    await tester.tapAt(a);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 48));
    expect(calls, [0]);
    expect(tester.getCenter(glass).dx, inExclusiveRange(a.dx, b.dx));
    expect(tester.getCenter(glass).dy, lessThan(a.dy - 1));
    // 落地前反向再按，从上一帧继续，不闪回任一端点。
    final midway = tester.getCenter(glass);
    final back = await tester.startGesture(b);
    await tester.pump();
    expect((tester.getCenter(glass) - midway).distance, lessThan(3));
    // 弹簧先消掉向左的速度，再转向右侧，而不是反手一按就掉头。
    await tester.pump(const .new(milliseconds: 16));
    expect(tester.getCenter(glass).dx, lessThan(midway.dx));
    await tester.pump(const .new(milliseconds: 220));
    expect(tester.getCenter(glass).dx, inExclusiveRange(midway.dx, b.dx));
    await back.cancel();
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(calls, [0]);
    expect(tester.widget<Div>(label('A')).selected, isTrue);
  });

  testWidgets('起跳途中改为拖动，逐渐追上触点，接管后反向也不重播动画', (tester) async {
    await tester.pumpWidget(
      host(
        const ButtonGroup<int>.single(
          block: true,
          value: 0,
          children: [
            .new(value: 0, label: 'One'),
            .new(value: 1, label: 'Two'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final end = tester.getCenter(label('Two'));
    final press = await tester.startGesture(end);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 16));
    final early = tester.getCenter(glass);
    await press.moveBy(const .new(-8, 0));
    await tester.pump(const .new(milliseconds: 8));
    expect(tester.getCenter(glass).dx, inExclusiveRange(early.dx, end.dx - 8));
    for (final dx in [-25.0, -16.0, -3.0]) {
      await press.moveTo(end.translate(dx, 0));
      await tester.pump(const .new(milliseconds: 8));
      expect(tester.getCenter(glass).dx, closeTo(end.dx + dx, .1));
      expect(tester.getCenter(glass).dy, closeTo(end.dy, .1));
    }
    await press.cancel();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(label('One')).selected, isTrue);
  });

  testWidgets('工具栏从本组唯一激活项起跳，取消不执行，减少动态效果时直接定位', (tester) async {
    final calls = <String>[];
    final warm = ValueNotifier(true);
    addTearDown(warm.dispose);
    final bar = ValueListenableBuilder(
      valueListenable: warm,
      builder: (_, value, _) => IosToolbar(
        items: [
          .new(label: 'Warm', selected: value, onPressed: () => calls.add('Warm')),
          .new(
            label: 'Cool',
            selected: !value,
            onPressed: () {
              calls.add('Cool');
              warm.value = false;
            },
          ),
          const .spacer(),
          .new(label: 'Flip', selected: true, onPressed: () => calls.add('Flip')),
        ],
      ),
    );
    for (final reduce in [true, false]) {
      await tester.pumpWidget(host(bar, reduce: reduce));
      await tester.pumpAndSettle();
      final start = tester.getCenter(label('Warm'));
      final end = tester.getCenter(label('Cool'));
      final press = await tester.startGesture(end);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 40));
      final center = tester.getCenter(glass);
      if (reduce) {
        expect(center.dx, closeTo(end.dx, .1));
        expect(center.dy, closeTo(end.dy, .1));
      } else {
        expect(center.dx, inExclusiveRange(start.dx, end.dx));
        expect(center.dy, lessThan(start.dy - 1));
      }
      await press.cancel();
      await tester.pumpAndSettle();
      expect(glass, findsNothing);
      expect(calls, isEmpty);
    }
    await tester.tapAt(tester.getCenter(label('Cool')));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 48));
    expect(glass, findsOneWidget);
    final a = tester.getCenter(label('Warm')).dx;
    final b = tester.getCenter(label('Cool')).dx;
    expect((tester.getCenter(glass).dx - a) / (b - a), closeTo(.13, .03));
    await tester.pump(const .new(milliseconds: 192));
    expect((tester.getCenter(glass).dx - a) / (b - a), closeTo(.88, .03));
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(calls, ['Cool']);
  });

  testWidgets('没有常驻选项的工具组松手立即执行，但镜面在原处逐渐收回', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        IosToolbar(
          items: [
            .new(label: 'Flip', onPressed: () => calls.add('Flip')),
            .new(label: 'Grid', onPressed: () => calls.add('Grid')),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final press = await tester.startGesture(tester.getCenter(label('Flip')));
    await tester.pumpAndSettle();
    final held = tester.getRect(glass);
    await press.up();
    await tester.pump();
    await tester.pump();
    expect(calls, ['Flip']);
    await tester.pump(const .new(milliseconds: 100));
    final fading = tester.getRect(glass);
    expect(fading.center, held.center);
    expect(fading.height, inExclusiveRange(held.height - 8, held.height));
    expect(tester.widget<Div>(glass).style!.opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(calls, ['Flip']);

    // 按下和松手在同一帧，不能跳过整个抬升过程，也不能等动画结束才执行命令。
    await tester.tapAt(tester.getCenter(label('Grid')));
    await tester.pump();
    await tester.pump();
    expect(calls, ['Flip', 'Grid']);
    await tester.pump(const .new(milliseconds: 90));
    expect(glass, findsOneWidget);
    expect(tester.getCenter(glass).dx, closeTo(tester.getCenter(label('Grid')).dx, .1));
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
  });

  testWidgets('偏心起手每帧移动 3 像素，跨分段不能停住再跳，反向也应当帧跟手', (tester) async {
    await tester.pumpWidget(
      host(
        const ButtonGroup<int>.single(
          block: true,
          value: 26,
          children: [
            .new(value: 18, label: 'iOS 18'),
            .new(value: 26, label: 'iOS 26'),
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
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        ButtonGroup<int>.single(
          block: true,
          modelValue: model,
          children: const [
            .new(value: 0, label: 'Left'),
            .new(value: 1, label: 'Right'),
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
        BottomTabBar(
          selectedIndex: 2,
          children: const [
            .new(icon: null, label: 'Explore'),
            .new(icon: null, label: 'Map'),
            .new(icon: null, label: 'Saved'),
          ],
          onChanged: calls.add,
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
        ButtonGroup<int?>.single(
          mandatory: true,
          block: false,
          modelValue: model,
          onChanged: calls.add,
          children: const [
            .new(value: 0, label: 'A'),
            .new(value: 1, label: 'Longer'),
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
          BottomTabBar(
            selectedIndex: 0,
            style: .new(vars: {Tokens.bottomTabBar: IosTabsThemeData(followFinger: follow)}),
            children: const [
              .new(icon: null, label: 'A'),
              .new(icon: null, label: 'B'),
              .new(icon: null, label: 'C', enabled: false),
            ],
            onChanged: calls.add,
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
