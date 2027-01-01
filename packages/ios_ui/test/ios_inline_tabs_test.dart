import 'package:core_widgets/cores.dart' show Div, TouchActionScope;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final glass = find.byWidgetPredicate((w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null);

  Widget host(Widget child, {double width = 360, IosVersion version = .ios26, TextDirection direction = .ltr}) {
    Components.instance = IosComponents(version: version);
    return MediaQuery(
      data: const .new(),
      child: Directionality(
        textDirection: direction,
        child: App(
          child: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );
  }

  for (final version in IosVersion.values) {
    testWidgets('$version 固定页签越界横移只绘制指示器，松手后按需创建正文并保留旧页状态', (tester) async {
      final calls = <int?>[];
      final built = <int>[];
      final model = ValueNotifier<int?>(0);
      addTearDown(model.dispose);
      await tester.pumpWidget(
        host(
          Tabs<int>(
            modelValue: model,
            onChanged: calls.add,
            tabs: [
              for (var i = 0; i < 3; i++)
                .new(
                  value: i,
                  label: 'Tab$i',
                  child: Builder(
                    builder: (_) {
                      built.add(i);
                      return Div(child: 'Body$i');
                    },
                  ),
                ),
            ],
          ),
          version: version,
        ),
      );
      await tester.pumpAndSettle();
      expect(built, [0]);
      Offset center(int i) => tester.getCenter(label('Tab$i'));
      final first = tester.element(label('Body0'));
      await tester.dragFrom(center(0), center(2) - center(0), kind: .mouse);
      await tester.pumpAndSettle();
      expect(model.value, 0);
      expect(calls, isEmpty);
      final drag = await tester.startGesture(center(0));
      await tester.pumpAndSettle();
      final start = center(0);
      final end = center(2);
      for (var i = 1; i <= 28; i++) {
        await drag.moveTo(Offset.lerp(start, end, i / 28)!.translate(0, -65));
        await tester.pump(const .new(milliseconds: 8));
      }
      expect(glass, version == .ios26 ? findsOneWidget : findsNothing);
      expect(built, [0]);
      expect(model.value, 0);
      expect(calls, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(calls, [2]);
      expect(model.value, 2);
      expect(built, [0, 2]);
      expect(label('Body2'), findsOneWidget);
      model.value = 0;
      await tester.pumpAndSettle();
      expect(tester.element(label('Body0')), same(first));
      expect(calls, [2, 0]);
      // 横向先移动超过滑动阈值，固定栏内置的标题视口也不能抢走本次滑选。
      final sideways = await tester.startGesture(start);
      for (var i = 1; i <= 10; i++) {
        await sideways.moveTo(.lerp(start, center(1), i / 10)!);
        await tester.pump(const .new(milliseconds: 8));
      }
      await sideways.moveTo(center(1).translate(0, 100));
      await sideways.up();
      await tester.pumpAndSettle();
      expect(calls, [2, 0, 1]);
      expect(label('Body1'), findsOneWidget);
    });
  }

  testWidgets('RTL 禁用项、关闭越界跟随和键盘导航相互独立', (tester) async {
    final calls = <int?>[];
    await tester.pumpWidget(
      host(
        Tabs<int>(
          autofocus: true,
          style: .new(vars: {Tokens.tabs: IosTabsThemeData(followFinger: false)}),
          onChanged: calls.add,
          tabs: const [
            .new(value: 0, label: 'A'),
            .new(value: 1, label: 'B', disabled: true),
            .new(value: 2, label: 'C'),
          ],
        ),
        direction: .rtl,
      ),
    );
    await tester.pumpAndSettle();
    Offset at(String s) => tester.getCenter(label(s));
    expect(at('A').dx, greaterThan(at('C').dx));
    for (final pos in [at('B'), at('C').translate(0, 95)]) {
      final drag = await tester.startGesture(at('A'));
      await drag.moveTo(at('C'));
      await drag.moveTo(pos);
      await drag.up();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, [2]);
  });

  testWidgets('标题过多时横拖只滚动，变宽后恢复滑选并保留当前页；移除页签不误写外部值', (tester) async {
    final model = ValueNotifier<int?>(0);
    addTearDown(model.dispose);
    final calls = <int?>[];
    Widget tabs(double width, {int length = 5}) => host(
      Tabs<int>(
        modelValue: model,
        onChanged: calls.add,
        tabStyle: const .new(minWidth: 74),
        tabs: [
          for (var i = 0; i < length; i++)
            .new(
              value: i,
              label: 'T$i',
              child: Div(child: 'P$i'),
            ),
        ],
      ),
      width: width,
    );
    await tester.pumpWidget(tabs(190));
    await tester.pumpAndSettle();
    expect(find.byType(TouchActionScope), findsNothing);
    final x = tester.getCenter(label('T0')).dx;
    await tester.dragFrom(tester.getCenter(label('T1')), const .new(-125, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(label('T0')).dx, lessThan(x - 30));
    expect(calls, isEmpty);
    model.value = 4;
    await tester.pumpAndSettle();
    expect(label('P4'), findsOneWidget);
    await tester.pumpWidget(tabs(420));
    await tester.pumpAndSettle();
    expect(find.byType(TouchActionScope), findsOneWidget);
    expect(label('P4'), findsOneWidget);
    await tester.pumpWidget(tabs(420, length: 3));
    await tester.pumpAndSettle();
    expect(label('P0'), findsOneWidget);
    expect(model.value, 4);
    expect(calls, [4]);
  });
}
