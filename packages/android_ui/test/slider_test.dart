import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupBubble, Tooltip;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final first = find.byKey(ValueKey('slider-thumb-0'));
  final last = find.byKey(ValueKey('slider-thumb-1'));
  Widget host(Widget slider, {TextDirection direction = .ltr, bool vertical = false}) => AndroidTestHost.build(
    SizedBox(
      width: vertical ? 48 : 240,
      height: vertical ? 240 : null,
      child: Card(child: slider),
    ),
    direction: direction,
  );

  testWidgets('鼠标拖动联动模型，气泡跟随端点，松手恢复悬停后移出才退场', (tester) async {
    final model = ValueNotifier(42.0);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(Slider<double>(modelValue: model, valueLabelFormat: (value, _) => '${value.toInt()}%')),
    );
    final card = tester.getRect(find.byType(Card));
    final drag = await tester.startGesture(tester.getCenter(first), kind: .mouse);
    addTearDown(drag.removePointer);
    await drag.moveBy(Offset(25, 0));
    await drag.moveBy(Offset(50, 0));
    await tester.pumpAndSettle();
    expect(model.value, greaterThan(42));
    final bubble = find.byType(PopupBubble);
    expect(bubble, findsOneWidget);
    expect(tester.getRect(bubble).top, lessThan(card.top));
    expect((tester.getCenter(bubble).dx - tester.getCenter(first).dx).abs(), lessThan(1));
    final cardRender = tester.renderObject(find.byType(Card));
    RenderObject? node = tester.renderObject(bubble);
    while (node != null) {
      expect(identical(node, cardRender), isFalse, reason: '气泡必须绘制在 Overlay，而不是卡片的裁剪子树');
      node = node.parent;
    }
    final label = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(label.message, '${model.value.toInt()}%');
    await drag.up();
    await tester.pumpAndSettle();
    expect(bubble, findsOneWidget, reason: '解锁后鼠标仍在端点上，自动提示由悬停接续');
    await drag.moveTo(card.bottomRight + const .new(30, 30));
    await tester.pumpAndSettle();
    expect(bubble, findsNothing);

    await drag.down(tester.getCenter(first));
    await drag.moveBy(const .new(-30, 0));
    await drag.moveBy(const .new(-20, 90));
    await tester.pumpAndSettle();
    expect(bubble, findsOneWidget, reason: '拖出卡片时按压仍有效');
    await drag.up();
    await tester.pumpAndSettle();
    expect(bubble, findsNothing);
  });

  testWidgets('触屏拖动松手后不留下悬停气泡', (tester) async {
    await tester.pumpWidget(host(const Slider<double>(value: 42)));
    final touch = await tester.startGesture(tester.getCenter(first));
    await touch.moveBy(const .new(32, 0));
    await tester.pumpAndSettle();
    expect(find.byType(PopupBubble), findsOneWidget);
    await touch.up();
    await tester.pumpAndSettle();
    expect(find.byType(PopupBubble), findsNothing);
  });

  testWidgets('区间两端各自保留提示，主题箭头可关闭，禁用后不再显示', (tester) async {
    final key = GlobalKey<SliderState<List<double>>>();
    Widget page(bool disabled) => host(
      Div(
        style: .new(vars: {Tokens.tooltip: TooltipThemeData(arrow: false)}),
        child: Slider<List<double>>.range(
          key: key,
          value: [20, 75],
          disabled: disabled,
          valueLabelDisplay: .on,
          valueLabelFormat: (value, _) => '${value.toInt()}元',
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    final labels = find.byWidgetPredicate((w) => w is Div && (w.child == '20元' || w.child == '75元'));
    expect(labels, findsNWidgets(2));
    expect(find.byType(PopupBubble), findsNothing, reason: '没有箭头时由 Tooltip 直接绘制文字面板');
    expect(key.currentState!.valueText(0), '20元');
    expect(key.currentState!.valueText(1), '75元');
    expect(tester.getCenter(last).dx, greaterThan(tester.getCenter(first).dx));
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(labels, findsNothing);
    expect(find.byType(PopupBubble), findsNothing);
  });

  testWidgets('刻度、RTL 键盘与竖向方向沿用基础值约束', (tester) async {
    final key = GlobalKey<SliderState<double>>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final model = ValueNotifier(3.0);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Slider<double>(key: key, focusNode: focus, modelValue: model, max: 8, step: 1, marks: true),
        direction: .rtl,
      ),
    );
    expect(key.currentState!.marks.length, 9);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 4);
    model.value = 0;
    await tester.pumpWidget(host(Slider<double>(key: key, modelValue: model, orientation: .vertical), vertical: true));
    final start = tester.getCenter(first);
    await tester.tapAt(start - Offset(0, 110));
    await tester.pumpAndSettle();
    expect(key.currentState!.value, greaterThan(0));
    expect(tester.getCenter(first).dy, lessThan(start.dy));
  });

  testWidgets('提交模式取消预览不回写，局部主题尺寸和颜色不影响值模型', (tester) async {
    final model = ValueNotifier(20.0);
    addTearDown(model.dispose);
    final key = GlobalKey<SliderState<double>>();
    await tester.pumpWidget(
      host(
        Slider<double>(
          key: key,
          modelValue: model,
          relativeDrag: true,
          commitOnEnd: true,
          style: .new(
            vars: {
              Tokens.slider: SliderThemeData(
                thumbSize: .square(26),
                trackHeight: 8,
                height: 56,
                color: .new(0xff123456),
              ),
            },
          ),
        ),
      ),
    );
    expect(tester.getSize(first), Size(26, 26));
    expect(tester.getSize(find.byType(Slider<double>)).height, 56);
    final drag = await tester.startGesture(tester.getCenter(first));
    await drag.moveBy(Offset(25, 0));
    await drag.moveBy(Offset(50, 0));
    await tester.pump();
    expect(key.currentState!.previewValue, greaterThan(20));
    expect(model.value, 20);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(model.value, 20);
    expect(key.currentState!.changing, isFalse);
    expect(tester.takeException(), isNull);
  });
}
