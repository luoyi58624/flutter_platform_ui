import 'package:docs/examples/ios_ui/swipe_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏收件箱支持全滑归档、撤销和整组折叠', (tester) async {
    await tester.preview(iosSwipeActions(), height: 482);
    await tester.drag(
      find.byType(CupertinoSwipeActions).first,
      const .new(-189, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.label('Nora'), findsNothing);
    await tester.tapLabel('Undo');
    expect(tester.label('Nora'), findsOneWidget);
    await tester.tapLabel('Inbox');
    expect(tester.label('Maya'), findsNothing);
    await tester.tapLabel('Inbox');
    await tester.tapLabel('Maya');
    expect(tester.label('2'), findsOneWidget);
  });
}
