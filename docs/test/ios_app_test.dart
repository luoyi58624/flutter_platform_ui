import 'package:docs/examples/ios_ui/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS 切换标签回到详情，重复轻点标签回到列表', (tester) async {
    await tester.preview(iosApp(), height: 454);
    await tester.tapLabel('Kyoto');
    expect(tester.label('A day in Kyoto'), findsOneWidget);
    await tester.tapLabel('Saved');
    expect(tester.label('Oslo'), findsWidgets);
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    await tester.tapLabel('Explore');
    expect(tester.label('A day in Kyoto'), findsOneWidget);
    await tester.tapLabel('Explore');
    expect(tester.label('Kyoto'), findsWidgets);
    expect(tester.label('A day in Kyoto'), findsNothing);
  });
}
