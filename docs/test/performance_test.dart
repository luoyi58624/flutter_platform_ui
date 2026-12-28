import 'package:core_widgets/cores.dart' show Div;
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
          child: const Center(child: SizedBox(width: 280, height: 176, child: PerformanceExample())),
        ),
      ),
    );
  }

  testWidgets('打开和重建时不测量，点击后依次挂载六项，项间留一帧空占位', (tester) async {
    await open(tester);
    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pumpAndSettle();
    expect(find.text('开始测试'), findsOneWidget);
    final table = tester.element(find.byType(Table));
    expect(find.text('—'), findsNWidgets(9));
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
    expect(tester.element(find.byType(Table)), same(table));
    expect(find.text('开始测试'), findsOneWidget);
    expect(result, findsNWidgets(6));
    final comparisons = find.textContaining(RegExp(r'^[+-]?\d+\.\d%$'));
    expect(comparisons, findsNWidgets(3));
    // 直接读按钮这一轮的表格，不另起一条计时路径，也不把 Debug/JIT 耗时用作断言。
    final changes = tester.widgetList<Text>(comparisons).map((text) => text.data).toList();
    debugPrint('100 行首挂相对 Flutter：宽高 ${changes[0]}，背景色 ${changes[1]}，文字 ${changes[2]}');
  });

  testWidgets('重建保留原有结果，再点同一个按钮才开始下一轮', (tester) async {
    await open(tester);
    await tester.tap(find.text('开始测试'));
    await tester.pumpAndSettle();
    final before = tester.widgetList<Text>(result).map((text) => text.data).toList();
    expect(before, hasLength(6));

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
    expect(result, findsNWidgets(6));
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
