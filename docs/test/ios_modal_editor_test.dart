import 'package:docs/examples/ios_ui/popup_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏面板的草稿、提交、丢弃和保存相互独立', (tester) async {
    await tester.preview(iosPopupRoute(), height: 442);
    final slider = find.byType(CupertinoSlider);
    for (final choice in ['Cancel', 'Discard', 'Save']) {
      await tester.tapLabel('Quality');
      await tester.drag(slider, const .new(130, 0));
      await tester.pumpAndSettle();
      if (choice == 'Cancel') {
        await tester.tapAt(
          tester
              .getTopLeft(find.byType(CupertinoPageScaffold))
              .translate(22, 16),
        );
        await tester.pumpAndSettle();
        expect(tester.label('80%'), findsOneWidget);
        continue;
      }
      await tester.tapLabel('Apply');
      expect(tester.label('100%'), findsOneWidget);
      await tester.tapLabel('Finish');
      await tester.tapLabel(choice);
      expect(
        tester.label(choice == 'Discard' ? '80%' : '100%'),
        findsOneWidget,
      );
    }
    expect(tester.label('Saved: 100%'), findsOneWidget);
  });
}
