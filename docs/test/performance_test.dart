import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, DivElement;
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:docs/examples/div/performance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final result = find.textContaining(RegExp(r'^\d+\.\d{3} ms$'));
  final empty = find.byWidget(EmptyWidget.instance);
  final boxes = find.byWidgetPredicate((w) => w is SizedBox && w.width == 48 && w.height == 8);
  final blue = find.byWidgetPredicate((w) => w is ColoredBox && w.color == const .new(0xff0066cc));

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const .new(textScaler: .linear(1.1)),
        child: Directionality(
          textDirection: .ltr,
          child: const Center(child: SizedBox(width: 280, height: 208, child: PerformanceExample())),
        ),
      ),
    );
  }

  // 沿用同一轮的两个挂载帧，对照实际布局和解析后的样式，不预先构建按钮。
  Future<void> checkButtons(WidgetTester tester) async {
    final labels = find.text('确认');
    final buttons = find.byType(Button);
    expect(empty, findsOneWidget);
    expect(buttons, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(labels, findsNWidgets(100));
    expect(buttons, findsNothing);
    final label = tester.element(labels.first);
    final text = label.widget as Text;
    final tap = label.findAncestorWidgetOfExactType<GestureDetector>()!;
    final padding = label.findAncestorWidgetOfExactType<Padding>()!.padding;
    final decoration = label.findAncestorWidgetOfExactType<DecoratedBox>()!.decoration as BoxDecoration;
    final bounds = tester.getRect(find.byWidget(tap).first);
    expect(tap.onTap, isNotNull);
    expect(Focus.of(label, createDependency: false).skipTraversal, isTrue);
    expect(bounds.size, const Size(112, 44));
    expect(tester.getCenter(labels.first), bounds.center);

    await tester.pump();
    expect(empty, findsOneWidget);
    expect(labels, findsNothing);
    expect(buttons, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(buttons, findsNWidgets(100));
    final button = tester.element<DivElement>(buttons.first);
    final style = button.currentStyle;
    expect(button.widget.child, text.data);
    expect(button.widget.event?.onTap, isNotNull);
    expect(button.focusNode?.skipTraversal, isTrue);
    expect(tester.getRect(buttons.first), bounds);
    expect(style.box.alignment, Alignment.center);
    expect(style.box.padding, padding);
    expect(style.box.borderRadius, decoration.borderRadius);
    expect(style.box.bgColor, decoration.color);
    expect(style.textStyle.color, text.style!.color);
    expect(style.textStyle.fontSize, text.style!.fontSize);
    expect(style.textStyle.fontWeight, text.style!.fontWeight);
    expect(style.textStyle.height, text.style!.height);
    expect(style.maxLines, text.maxLines);
    expect(result, findsNothing);

    await tester.pump();
    expect(buttons, findsNothing);
  }

  testWidgets('打开和重建时不测量，点击后依次挂载八项，项间留一帧空占位', (tester) async {
    await open(tester);
    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pumpAndSettle();
    expect(find.text('开始测试'), findsOneWidget);
    final table = tester.element(find.byType(Table));
    expect(find.text('—'), findsNWidgets(12));
    expect(find.text('Div / Button'), findsOneWidget);
    expect(find.text('按钮').hitTestable(), findsOneWidget);
    expect(find.byType(Button), findsNothing);
    expect(find.text('确认'), findsNothing);
    expect(result, findsNothing);
    await tester.tap(find.text('开始测试'));
    await tester.pump();
    expect(tester.element(find.byType(Table)), same(table));
    for (final scene in ['宽高', '背景色', '文字']) {
      expect(find.text(scene), findsOneWidget);
      expect(empty, findsOneWidget);
      expect(find.byType(Div), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      expect(scene == '文字' ? find.text('Ag') : boxes, findsNWidgets(100));
      expect(blue, scene == '背景色' ? findsNWidgets(100) : findsNothing);

      await tester.pump();
      expect(empty, findsOneWidget);
      expect(boxes, findsNothing);
      expect(find.text('Ag'), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      expect(find.byType(Div), findsNWidgets(100));
      expect(tester.element(find.byType(Table)), same(table));
      final row = tester.widget<Div>(find.byType(Div).first);
      expect(row.style?.bgColor, scene == '背景色' ? const Color(0xff0066cc) : null);
      expect(row.child, scene == '文字' ? 'Ag' : null);
      if (scene == '文字') {
        final context = tester.element(find.byType(Div).first);
        expect(MediaQuery.textScalerOf(context), TextScaler.noScaling);
      }
      expect(result, findsNothing);
      await tester.pump();
    }
    expect(find.byType(Div), findsNothing);
    await checkButtons(tester);
    expect(tester.element(find.byType(Table)), same(table));
    expect(find.text('开始测试'), findsOneWidget);
    expect(result, findsNWidgets(8));
    final comparisons = find.textContaining(RegExp(r'^[+-]?\d+\.\d%$'));
    expect(comparisons, findsNWidgets(4));
    // 直接读本轮表格，不另起一条计时路径，也不把 Debug/JIT 耗时用作断言。
    final times = tester.widgetList<Text>(result).map((text) => text.data).toList();
    final changes = tester.widgetList<Text>(comparisons).map((text) => text.data).toList();
    debugPrint(
      '100 行首挂相对 Flutter：宽高 ${changes[0]}，背景色 ${changes[1]}，文字 ${changes[2]}，'
      '按钮 ${changes[3]}（Flutter ${times[6]}，Button ${times[7]}）',
    );
  });

  testWidgets('重建保留原有结果，再点同一个按钮才开始下一轮', (tester) async {
    await open(tester);
    await tester.tap(find.text('开始测试'));
    await tester.pumpAndSettle();
    final before = tester.widgetList<Text>(result).map((text) => text.data).toList();
    expect(before, hasLength(8));

    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pump();
    expect(tester.widgetList<Text>(result).map((text) => text.data), orderedEquals(before));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tap(find.text('开始测试'));
    await tester.pump();
    expect(empty, findsOneWidget);
    await tester.pump();
    expect(boxes, findsNWidgets(100));
    expect(tester.widgetList<Text>(result).map((text) => text.data), orderedEquals(before));
    await tester.pumpAndSettle();
    expect(result, findsNWidgets(8));
  });

  testWidgets('运行中关闭预览会停止后续挂载', (tester) async {
    await open(tester);
    await tester.tap(find.text('开始测试'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
