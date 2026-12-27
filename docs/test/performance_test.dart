import 'package:core_widgets/cores.dart' show Div;
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:docs/preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final toggle = find.byType(Switch);
  final result = find.textContaining(RegExp(r'^\d+\.\d{3} ms$'));
  final empty = find.byWidget(EmptyWidget.instance);
  final boxes = find.byWidgetPredicate((w) => w is SizedBox && w.width == 48 && w.height == 8);
  final blue = find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xff0066cc));

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.1)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SizedBox(width: 280, height: 372, child: divPerformance())),
        ),
      ),
    );
  }

  testWidgets('全部测试：一键依次挂载六项，相邻两项之间必须有一帧空占位', (tester) async {
    await open(tester);
    expect(find.text('未测量'), findsNWidgets(6));
    await tester.tap(find.text('全部测试'));
    for (final scene in ['宽高', '背景色', '文字']) {
      await tester.pump();
      expect(empty, findsOneWidget);
      expect(find.byType(Div), findsNothing);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      expect(tester.widget<Switch>(toggle).onChanged, isNull);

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
      final row = tester.widget<Div>(find.byType(Div).first);
      expect(row.style?.bgColor, scene == '背景色' ? const Color(0xff0066cc) : null);
      expect(row.child, scene == '文字' ? 'Ag' : null);
      if (scene == '文字') {
        final context = tester.element(find.byType(Div).first);
        expect(MediaQuery.textScalerOf(context), TextScaler.noScaling);
      }
      expect(result, findsNothing);
    }
    await tester.pumpAndSettle();
    expect(empty, findsOneWidget);
    expect(find.byType(Div), findsNothing);
    expect(find.text('已测 6 / 6 项'), findsOneWidget);
    expect(result, findsNWidgets(6));
    expect(find.textContaining(RegExp(r'^[+-]?\d+\.\d%$')), findsNWidgets(3));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('单项复测保留样本；从已挂载状态开始全部测试也先卸载', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^文字 Div')));
    await tester.pumpAndSettle();
    expect(find.text('文字 · Div'), findsOneWidget);
    expect(empty, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(Div), findsNWidgets(100));
    expect(result, findsOneWidget);

    await tester.tap(find.text('全部测试'));
    await tester.pump();
    expect(empty, findsOneWidget);
    await tester.pumpAndSettle();
    expect(result, findsNWidgets(6));
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(empty, findsOneWidget);
  });

  testWidgets('运行中关闭预览会停止后续挂载', (tester) async {
    await open(tester);
    await tester.tap(find.text('全部测试'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
