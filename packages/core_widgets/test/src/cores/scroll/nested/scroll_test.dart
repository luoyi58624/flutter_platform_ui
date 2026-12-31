import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/nested/chain.dart';
import 'package:core_widgets/src/cores/scroll/nested/scroll.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';

class _Parent extends NestedScrollParent {
  final sources = <ScrollDeltaSource>[];

  @override
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) => sources.add(source);

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    sources.add(source);
    return unconsumed;
  }
}

void main() {
  testWidgets('起拖与后续越界保持相同设备来源，显式允许的鼠标和触控板不是触摸', (tester) async {
    final parent = _Parent();
    final devices = <PointerDeviceKind, ScrollDeltaSource>{
      .touch: .touchDrag,
      .stylus: .touchDrag,
      .mouse: .pointerDrag,
      .trackpad: .pointerDrag,
    };
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: NestedScroll(
          parent: parent,
          child: Scroll(
            dragStartBehavior: .down,
            scrollBehavior: const ScrollBehavior().copyWith(dragDevices: devices.keys.toSet()),
            children: const [SizedBox(height: 1200)],
          ),
        ),
      ),
    );
    final list = find.byType(Scroll);
    for (final entry in devices.entries) {
      parent.sources.clear();
      if (entry.key == .trackpad) {
        await tester.trackpadFling(list, const .new(0, 90), 700);
      } else {
        await tester.drag(list, const .new(0, 90), kind: entry.key);
      }
      expect(parent.sources.length, greaterThan(1));
      expect(parent.sources, everyElement(entry.value), reason: entry.key.name);
      await tester.pumpAndSettle();
    }
  });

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
