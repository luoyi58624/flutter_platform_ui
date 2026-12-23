import 'package:base_ui/src/cores/selection/core/core.dart' show SelectionActions, selectionActionItems;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('底层动作只传类型与回调，不生成界面文案', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (value) {
          context = value;
          return const SizedBox.shrink();
        },
      ),
    );
    var copies = 0;
    final invoked = <ContextMenuButtonType>[];
    final items = selectionActionItems(
      context,
      SelectionActions(copy: () => copies++, selectAll: () {}, cut: () {}, paste: () {}, canCut: false),
      includeDisabled: true,
      onAction: invoked.add,
    );
    expect(items.map((item) => item.type), [
      ContextMenuButtonType.cut,
      ContextMenuButtonType.copy,
      ContextMenuButtonType.paste,
      ContextMenuButtonType.selectAll,
    ]);
    expect(items.map((item) => item.label), everyElement(isNull));
    expect(items.first.onPressed, isNull);
    items[1].onPressed!();
    expect(copies, 1);
    expect(invoked, [ContextMenuButtonType.copy]);
  });
}
