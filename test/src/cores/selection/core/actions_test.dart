import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/core.dart' show SelectionActions;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('内容端决定命令与权限，禁用项和未提供的操作不可执行', () {
    var copies = 0;
    final actions = SelectionActions(
      copy: () => copies++,
      selectAll: () {},
      cut: () => fail('禁用剪切'),
      paste: () {},
      canCut: false,
    );
    expect(actions.types, [
      ContextMenuButtonType.cut,
      ContextMenuButtonType.copy,
      ContextMenuButtonType.paste,
      ContextMenuButtonType.selectAll,
    ]);
    expect(actions.command(.cut), isNull);
    actions.command(.copy)!();
    expect(copies, 1);

    final doc = SelectionActions(copy: () {}, selectAll: () {});
    expect(doc.types, [ContextMenuButtonType.copy, ContextMenuButtonType.selectAll]);
    expect(doc.command(.paste), isNull);
    expect(doc.command(.cut), isNull);
  });
}
