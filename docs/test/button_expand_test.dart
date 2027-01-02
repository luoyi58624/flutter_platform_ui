import 'package:core_widgets/base_widgets.dart' show App, Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:docs/examples/base_widgets/button_expand.dart';
import 'package:docs/examples/cores/manual.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('详情行自行切换外观和读屏状态，不选中按钮', (tester) async {
    await tester.pumpWidget(App(child: baseButtonExpand()));
    final button = find.byType(Button);
    final initial = tester.widget<Button>(button).style!.bgColor;
    for (final open in [true, false]) {
      await tester.tap(button);
      await tester.pumpAndSettle();
      final data = tester.getSemantics(button).getSemanticsData();
      expect(data.label, 'Trip details');
      expect(data.flagsCollection.isExpanded.toBoolOrNull(), open);
      expect(data.flagsCollection.isSelected.toBoolOrNull(), isNull);
      expect(tester.widget<Button>(button).selected, isNull);
      expect(tester.widget<Button>(button).style!.bgColor != initial, open);
      expect(label(open ? '-' : '+'), findsOneWidget);
      expect(
        label('09:30   Bath to Bristol'),
        open ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('弹层开关的读屏状态跟随实际开关，而不是点击次数', (tester) async {
    await tester.pumpWidget(App(child: popupManual()));
    for (final ready in [false, true]) {
      if (ready) {
        await tester.tap(label('Select ticket'));
        await tester.pumpAndSettle();
      }
      await tester.tap(label('Details'));
      await tester.pumpAndSettle();
      final trigger = find.ancestor(
        of: label(ready ? 'Close' : 'Details'),
        matching: find.byWidgetPredicate(
          (w) => w is Div && w.semantics?.properties.button == true,
        ),
      );
      final data = tester.getSemantics(trigger).getSemanticsData();
      expect(data.flagsCollection.isExpanded.toBoolOrNull(), ready);
    }
  });
}
