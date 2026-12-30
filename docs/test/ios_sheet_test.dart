import 'package:docs/examples/ios_ui/sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS Sheet 在窄屏展开，编辑后取消或提交目的地', (tester) async {
    await tester.preview(iosSheet());
    final title = tester.label('Trips');
    final origin = tester.getTopLeft(title);
    await tester.tapLabel('Edit trip');
    expect(tester.getTopLeft(title).dx, greaterThan(origin.dx));
    await tester.tapLabel('Oslo');
    await tester.tapLabel('Cancel');
    expect(tester.label('Kyoto'), findsOneWidget);
    expect(tester.getTopLeft(title), origin);
    await tester.tapLabel('Edit trip');
    final handle = tester.getTopLeft(tester.label('Cancel'));
    await tester.tapAt(.new(400, handle.dy - 28));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(tester.label('Cancel')).dy,
      lessThan(handle.dy - 100),
    );
    await tester.tapLabel('Porto');
    await tester.tapLabel('Save');
    expect(tester.label('Porto'), findsOneWidget);
    expect(tester.label('Kyoto'), findsNothing);
  });
}
