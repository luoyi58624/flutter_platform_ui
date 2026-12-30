import 'package:docs/examples/ios_ui/scroll_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('iOS 两种滚动实现刷新同一个收件箱', (tester) async {
    await tester.preview(iosScrollView(), height: 460);
    for (final index in [1, 2]) {
      if (index == 2) {
        await tester.tapLabel('Sliver');
        expect(find.byType(CupertinoSliverScrollView), findsOneWidget);
        final bar = tester.widget<CupertinoScrollbar>(
          find.byType(CupertinoScrollbar),
        );
        expect(bar.controller!.hasClients, isTrue);
        bar.controller!.jumpTo(120);
        await tester.pumpAndSettle();
        expect(bar.controller!.offset, 120);
        bar.controller!.jumpTo(0);
        await tester.pumpAndSettle();
      }
      await tester.dragFrom(const .new(400, 260), const .new(0, 295));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 650));
      await tester.pumpAndSettle();
      expect(tester.label('Updates: $index'), findsWidgets);
      expect(tester.label('Ticket ${100 + index}'), findsWidgets);
    }
  });
}
