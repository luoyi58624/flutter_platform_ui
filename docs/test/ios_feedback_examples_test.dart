import 'package:docs/examples/ios_ui/feedback.dart';
import 'package:docs/examples/ios_ui/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('进度示例在两种模式之间切换时保留实际计数', (tester) async {
    await tester.preview(iosProgress(), height: 336);
    expect(tester.label('3/5'), findsOneWidget);
    final stepper = tester.getCenter(find.byType(CupertinoStepper));
    await tester.tapAt(stepper.translate(29, 0));
    await tester.pumpAndSettle();
    expect(tester.label('4/5'), findsOneWidget);
    await tester.tapAt(tester.getCenter(tester.label('Estimate')));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 270));
    expect(tester.label('...'), findsOneWidget);
    await tester.tapLabel('Show count');
    expect(tester.label('4/5'), findsOneWidget);
  });

  testWidgets('窄屏归档后可从横幅或空状态恢复，提示自动退场', (tester) async {
    await tester.preview(iosFeedback(), height: 428);
    for (final action in ['Undo', 'Restore']) {
      await tester.tapLabel('Archive');
      expect(tester.label('No messages'), findsOneWidget);
      if (action == 'Restore') {
        await tester.drag(find.byType(CupertinoBanner), const .new(0, -160));
        await tester.pumpAndSettle();
        expect(tester.label('Undo'), findsNothing);
      }
      await tester.tapLabel(action);
      expect(tester.label('Restored'), findsOneWidget);
      expect(tester.label('Nora'), findsOneWidget);
      await tester.pump(const .new(seconds: 3));
      await tester.pumpAndSettle();
      expect(tester.label('Restored'), findsNothing);
    }
  });
}
