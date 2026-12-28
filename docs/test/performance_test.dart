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

  // 沿用同一轮的两个挂载帧，核对按钮外观和布局，不预先构建样本。
  Future<void> checkButtons(WidgetTester tester) async {
    final labels = find.text('确认');
    final divs = find.byType(Div);
    expect(empty, findsOneWidget);
    expect(divs, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(labels, findsNWidgets(100));
    expect(divs, findsNothing);
    final label = tester.element(labels.first);
    final text = label.widget as Text;
    // 只检查样本行本身，不把预览容器或「开始测试」按钮计入对照。
    final layers = <Type>[];
    label.visitAncestorElements((element) {
      if (element.widget is Column) return false;
      layers.add(element.widget.runtimeType);
      return true;
    });
    expect(layers, [Center, Padding, DecoratedBox, SizedBox]);
    final box = label.findAncestorWidgetOfExactType<SizedBox>()!;
    final padding = label.findAncestorWidgetOfExactType<Padding>()!.padding;
    final decoration = label.findAncestorWidgetOfExactType<DecoratedBox>()!.decoration as BoxDecoration;
    final bounds = tester.getRect(find.byWidget(box).first);
    expect(bounds.size, const Size(112, 44));
    expect(tester.getCenter(labels.first), bounds.center);

    await tester.pump();
    expect(empty, findsOneWidget);
    expect(labels, findsNothing);
    expect(divs, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(divs, findsNWidgets(100));
    final div = tester.element<DivElement>(divs.first);
    final style = div.currentStyle;
    expect(div.widget.child, text.data);
    expect(div.widget.event, isNull);
    expect(div.widget.semantics, isNull);
    expect(div.focusNode, isNull);
    expect(tester.getRect(divs.first), bounds);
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
    expect(divs, findsNothing);
  }

  testWidgets('打开和重建时不测量，点击后依次挂载八项，项间留一帧空占位', (tester) async {
    await open(tester);
    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pumpAndSettle();
    expect(find.text('开始测试'), findsOneWidget);
    final table = tester.element(find.byType(Table));
    expect(find.text('—'), findsNWidgets(12));
    expect(find.text('Div'), findsOneWidget);
    expect(find.text('Button').hitTestable(), findsOneWidget);
    expect(find.byType(Div), findsNothing);
    expect(find.text('确认'), findsNothing);
    expect(result, findsNothing);
    await tester.tap(find.text('开始测试'));
    await tester.pump();
    expect(tester.element(find.byType(Table)), same(table));
    for (final scene in ['SizedBox', 'ColoredBox', 'Text']) {
      expect(find.text(scene), findsOneWidget);
      expect(empty, findsOneWidget);
      expect(find.byType(Div), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      expect(scene == 'Text' ? find.text('Ag') : boxes, findsNWidgets(100));
      expect(blue, scene == 'ColoredBox' ? findsNWidgets(100) : findsNothing);

      await tester.pump();
      expect(empty, findsOneWidget);
      expect(boxes, findsNothing);
      expect(find.text('Ag'), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      expect(find.byType(Div), findsNWidgets(100));
      expect(tester.element(find.byType(Table)), same(table));
      final row = tester.widget<Div>(find.byType(Div).first);
      expect(row.style?.bgColor, scene == 'ColoredBox' ? const Color(0xff0066cc) : null);
      expect(row.child, scene == 'Text' ? 'Ag' : null);
      if (scene == 'Text') {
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
      '100 行首挂相对 Flutter：SizedBox ${changes[0]}，ColoredBox ${changes[1]}，Text ${changes[2]}，'
      'Button ${changes[3]}（Flutter ${times[6]}，Div ${times[7]}）',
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
