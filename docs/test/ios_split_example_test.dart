import 'package:docs/examples/ios_ui/split_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('花卉手记从侧栏进入，折叠保留编辑器，返回后重新进入同一页可见原笔记', (tester) async {
    final field = find.byType(CupertinoTextField);
    final sidebar = find.byType(CupertinoSidebar<int>);
    final back = find.byType(CupertinoNavigationBarBackButton);
    await tester.preview(iosSplitView(), width: 716, height: 436);
    expect(tester.label('Choose a flower'), findsOneWidget);
    await tester.tapLabel('Poppy');
    expect(sidebar, findsOneWidget);
    expect(back, findsNothing);
    final state = tester.state<InputState>(field);
    await tester.tapAt(tester.getCenter(field));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('By the stream');
    await tester.pumpAndSettle();
    await tester.preview(iosSplitView(), height: 436);
    expect(tester.state(field), same(state));
    expect(sidebar, findsNothing);
    expect(state.text, 'By the stream');
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    await tester.tapLabel('Dahlia');
    expect(tester.state<InputState>(field).text, contains('hill garden'));
    await tester.tap(back);
    await tester.pumpAndSettle();
    await tester.tapLabel('Poppy');
    expect(tester.state<InputState>(field).text, 'By the stream');
  });
}
