import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:docs/examples/ios_ui/text_selection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

import 'ios_preview.dart';

void main() {
  testWidgets('窄屏文字选择收起尾部命令，更多菜单只改动原选词', (tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const .new(232, 490);
    await tester.preview(
      iosTextSelection(),
      height: 358,
      components: noteComponents,
    );
    final state = tester.state<InputState>(find.byType(CupertinoTextField));
    final start = state.text;
    final at = state
        .rectAtOffset(start.indexOf('marina') + 3, global: true)!
        .center;
    await tester.longPressAt(at);
    await tester.pumpAndSettle();
    expect(state.selection.textInside(start), 'marina');
    final bar = find.byType(CupertinoTextSelectionToolbar);
    final bounds = tester.getRect(bar);
    expect(bounds.left, greaterThanOrEqualTo(0));
    expect(bounds.right, lessThanOrEqualTo(232));
    final more = find.byKey(const ValueKey('floating-toolbar-more'));
    expect(more, findsOneWidget);
    await tester.tapAt(tester.getCenter(more));
    await tester.pumpAndSettle();
    final caps = find.byWidgetPredicate(
      (w) => w is Text && w.data == 'Caps' || w is Div && w.child == 'Caps',
    );
    await tester.tapAt(tester.getCenter(caps.hitTestable().last));
    await tester.pumpAndSettle();
    expect(state.text, start.replaceFirst('marina', 'MARINA'));
    expect(bar, findsNothing);
  });
}
