import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/nested/chain.dart';
import 'package:core_widgets/src/cores/scroll/nested/scroll.dart';
import 'package:flutter_test/flutter_test.dart';

class _Parent extends NestedScrollParent {}

void main() {
  testWidgets('更新协作方时复用嵌套节点，卸载后标记失效', (tester) async {
    late NestedScrollNode node;
    Widget tree(_Parent parent) => NestedScroll(
      parent: parent,
      child: Builder(
        builder: (context) {
          node = nestedScrollNodeOf(context)!;
          return const Div();
        },
      ),
    );
    await tester.pumpWidget(tree(_Parent()));
    final original = node;
    final next = _Parent();
    await tester.pumpWidget(tree(next));
    expect(node, same(original));
    expect(node.parent, same(next));
    expect(node.detached, isFalse);
    await tester.pumpWidget(const Div());
    expect(node.detached, isTrue);
  });
}
