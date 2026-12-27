import 'package:core_widgets/cores.dart' show Div;
import 'package:docs/preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('挂载性能：打开才挂 100 行，切换目标先清空，两边各保留上次读数', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.1)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SizedBox(width: 280, height: 372, child: divPerformance())),
        ),
      ),
    );

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final toggle = find.byType(Switch);
    final result = find.textContaining(RegExp(r'^\d+\.\d{3} ms$'));
    final boxes = find.byWidgetPredicate((w) => w is SizedBox && w.width == 48 && w.height == 8);
    final blue = find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xff0066cc));

    for (final scene in ['宽高', '背景色', '文字']) {
      await tap(find.text(scene));
      await tap(find.text('Flutter'));
      expect(find.text('未测量'), findsNWidgets(2));
      expect(find.byType(Div), findsNothing);
      expect(boxes, findsNothing);
      expect(find.text('Ag'), findsNothing);

      await tap(toggle);
      expect(scene == '文字' ? find.text('Ag') : boxes, findsNWidgets(100));
      expect(blue, scene == '背景色' ? findsNWidgets(100) : findsNothing);
      expect(result, findsOneWidget);

      await tap(find.text('Div'));
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(boxes, findsNothing);
      expect(find.text('Ag'), findsNothing);
      expect(find.byType(Div), findsNothing);
      await tap(toggle);
      expect(find.byType(Div), findsNWidgets(100));
      final row = tester.widget<Div>(find.byType(Div).first);
      expect(row.style?.bgColor, scene == '背景色' ? const Color(0xff0066cc) : null);
      expect(row.child, scene == '文字' ? 'Ag' : null);
      if (scene == '文字') {
        final context = tester.element(find.byType(Div).first);
        expect(MediaQuery.textScalerOf(context), TextScaler.noScaling);
      }
      expect(result, findsNWidgets(2));

      await tap(toggle);
      expect(find.byType(Div), findsNothing);
      expect(result, findsNWidgets(2));
    }
  });
}
