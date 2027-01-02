import 'package:core_widgets/cores.dart' show Div, TouchAction;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(
    Widget child, {
    IosVersion version = .ios26,
    bool contrast = false,
    bool reduce = false,
    TextDirection direction = .ltr,
  }) {
    Components.instance = IosComponents(version: version);
    return MediaQuery(
      data: .new(highContrast: contrast, disableAnimations: reduce),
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

  testWidgets('滑选始终跟随手指，取消时还原，越界松手时提交对应分段', (tester) async {
    final calls = <int?>[];
    final model = ValueNotifier<int?>(1);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        ButtonGroup<int?>.single(
          block: true,
          mandatory: true,
          modelValue: model,
          onChanged: calls.add,
          children: const [
            .new(value: 1, label: '日'),
            .new(value: 2, label: '周'),
            .new(value: 3, label: '月'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final day = tester.getCenter(label('日'));
    final week = tester.getCenter(label('周'));
    final month = tester.getCenter(label('月'));
    final first = await tester.startGesture(day);
    await tester.pumpAndSettle();
    expect(glass, findsOneWidget);
    expect(tester.getSize(glass).height, greaterThan(tester.getSize(label('日')).height));
    final origin = tester.getCenter(glass).dx;
    await first.moveTo(.lerp(day, week, .35)!);
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, inExclusiveRange(origin, week.dx));
    await first.moveTo(week);
    await first.moveTo(month);
    await tester.pumpAndSettle();
    expect(tester.getCenter(glass).dx, closeTo(month.dx, 1));
    expect(calls, isEmpty);
    await first.up();
    await tester.pumpAndSettle();
    expect(glass, findsNothing);
    expect(calls, [3]);
    expect(model.value, 3);
    for (final cancel in [true, false]) {
      final drag = await tester.startGesture(month);
      await drag.moveTo(day);
      if (cancel) {
        await drag.cancel();
      } else {
        await drag.moveTo(day.translate(0, -70));
        await drag.up();
      }
      await tester.pumpAndSettle();
      expect(calls, cancel ? [3] : [3, 1]);
      expect(glass, findsNothing);
    }
  });

  testWidgets('非等宽反向分段支持鼠标拖选；高对比度不启动折射', (tester) async {
    final calls = <int?>[];
    final model = ValueNotifier(1);
    addTearDown(model.dispose);
    final picker = ButtonGroup<int>.single(
      modelValue: model,
      block: false,
      onChanged: calls.add,
      children: const [
        .new(value: 1, label: 'A'),
        .new(value: 2, label: 'Longer'),
      ],
    );
    await tester.pumpWidget(host(picker, direction: .rtl, contrast: true, reduce: true));
    await tester.pumpAndSettle();
    final start = tester.getCenter(label('A'));
    final end = tester.getCenter(label('Longer'));
    expect(start.dx, greaterThan(end.dx));
    final drag = await tester.startGesture(start, kind: .mouse);
    await drag.moveTo(end);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(glass, findsNothing);
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, [2]);
    await tester.pumpWidget(host(picker, version: .ios18));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(label('Longer')).selected, isTrue);
  });

  testWidgets('底栏经过多项不切页，停在禁用项不执行，松手才通知最后一项一次', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      host(
        BottomTabBar(
          selectedIndex: 0,
          children: const [
            .new(icon: null, label: '甲'),
            .new(icon: null, label: '乙'),
            .new(icon: null, label: '丙', enabled: false),
            .new(icon: null, label: '丁'),
          ],
          onChanged: calls.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final enabled in [false, true]) {
      final drag = await tester.startGesture(tester.getCenter(label('甲')));
      await drag.moveTo(tester.getCenter(label('乙')));
      await tester.pumpAndSettle();
      expect(glass, findsOneWidget);
      await drag.moveTo(tester.getCenter(label('丙')));
      if (enabled) await drag.moveTo(tester.getCenter(label('丁')));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(calls, enabled ? [3] : isEmpty);
      expect(glass, findsNothing);
    }
    // 受控：调用方没有改变下标，不能把滑选预览冒充页面状态。
    expect(tester.widget<Div>(label('甲')).selected, isTrue);
  });

  testWidgets('短操作菜单跨过禁用行，可滑到另一命令或滑回取消', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      host(
        IosActionSheet<int>(
          actions: const [
            .new(value: 1, child: '复制'),
            .new(value: 2, child: '共享', disabled: true),
            .new(value: 3, child: '归档'),
          ],
          onSelected: calls.add,
          onCancel: () => calls.add(0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TouchAction), findsNWidgets(4));
    for (final end in ['共享', '归档', '取消']) {
      final drag = await tester.startGesture(tester.getCenter(label('复制')));
      await drag.moveTo(tester.getCenter(label('归档')));
      await drag.moveTo(tester.getCenter(label(end)));
      await drag.up();
      await tester.pumpAndSettle();
    }
    expect(calls, [3, 0]);
  });

  testWidgets('长菜单直接拖动只滚动，先长按再滑动才激活命令', (tester) async {
    final calls = <int>[];
    for (final height in [136.0, 268.0]) {
      await tester.pumpWidget(
        host(
          SizedBox(
            height: height,
            child: IosActionSheet<int>(
              key: ValueKey(height),
              actions: [for (var i = 0; i < 9; i++) .new(value: i, child: '操作$i')],
              onSelected: calls.add,
              onCancel: () => calls.add(-1),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = tester.getCenter(label('操作1'));
      final end = tester.getCenter(label('操作0'));
      final hold = await tester.startGesture(start);
      await tester.pump(const .new(milliseconds: 600));
      await hold.moveTo(end);
      await hold.up();
      await tester.pumpAndSettle();
      expect(calls, [0]);
      calls.clear();
      await tester.dragFrom(start, end - start);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(tester.getCenter(label('操作1')).dy, lessThan(start.dy));
    }
  });
}
