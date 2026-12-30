import 'package:docs/examples/ios_ui/scroll_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS 两种滚动实现刷新同一个收件箱', (tester) async {
    await tester.preview(iosScrollView(), height: 460);
    for (final index in [1, 2]) {
      if (index == 2) await tester.tapLabel('Sliver');
      await tester.dragFrom(const .new(400, 260), const .new(0, 295));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 650));
      await tester.pumpAndSettle();
      expect(tester.label('Updates: $index'), findsWidgets);
      expect(tester.label('Ticket ${100 + index}'), findsWidgets);
    }
  });
}
