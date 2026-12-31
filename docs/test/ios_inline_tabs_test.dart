import 'package:docs/examples/ios_ui/tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏页内标签：跟随开关即时生效，正文只在松手后切换并保留收藏', (tester) async {
    await tester.preview(iosTabs(), height: 360);
    await tester.tapLabel('Save');
    expect(tester.label('Saved'), findsOneWidget);
    for (final follow in [true, false]) {
      if (!follow) {
        await tester.tapAt(tester.getCenter(find.byType(CupertinoSwitch)));
        await tester.pumpAndSettle();
      }
      final drag = await tester.startGesture(
        tester.getCenter(tester.label('Today')),
      );
      await drag.moveTo(
        tester.getCenter(tester.label('Next')).translate(0, 78),
      );
      await tester.pumpAndSettle();
      expect(tester.label('Kyoto'), findsOneWidget);
      await drag.up();
      await tester.pumpAndSettle();
      if (follow) {
        expect(tester.label('Osaka'), findsOneWidget);
        expect(tester.label('Save'), findsOneWidget);
        await tester.tapLabel('Today');
      }
      expect(tester.label('Kyoto'), findsOneWidget);
      expect(tester.label('Saved'), findsOneWidget);
    }
  });
}
