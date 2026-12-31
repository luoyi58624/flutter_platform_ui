import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

/// 两个同级指针弹窗，其中一个隔着普通弹窗；第一项还可以打开下一层。
class _Tree {
  final root = GlobalKey<PopupState>();
  final first = GlobalKey<PopupState>();
  final nested = GlobalKey<PopupState>();
  final bridge = GlobalKey<PopupState>();
  final second = GlobalKey<PopupState>();
  final changes = <String>[];
  static const target = SizedBox(width: 80, height: 36);
  static const leaf = ValueKey('leaf');

  Future<void> mount(WidgetTester tester, {bool owned = false}) async {
    final app = ElTestApp(
      home: Popup.pointer(
        key: root,
        triggers: const {},
        builder: (_) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Popup.pointer(
              key: first,
              triggers: const {},
              transition: const PopupTransition.slide(duration: Duration(milliseconds: 200)),
              onOpenChanged: (open) => changes.add('first:$open'),
              builder: (_) => Popup.pointer(key: nested, triggers: const {}, builder: (_) => target, child: target),
              child: target,
            ),
            Popup(
              key: bridge,
              builder: (_) => Popup.pointer(
                key: second,
                triggers: const {},
                onOpenChanged: (open) => changes.add('second:$open'),
                builder: (_) => const SizedBox(key: leaf, width: 110, height: 50),
                child: target,
              ),
              child: target,
            ),
          ],
        ),
        child: target,
      ),
    );
    await tester.pumpWidget(owned ? EventEngin.root(child: app) : app);
    root.currentState!.open(position: const Offset(60, 60));
    await tester.pumpAndSettle();
    bridge.currentState!.open();
    await tester.pumpAndSettle();
  }
}

void main() {
  _Binding();
  testWidgets('跨元素弹窗替换同级指针分支，父层关闭时连同退场中的旧分支一起释放', (tester) async {
    final tree = _Tree();
    await tree.mount(tester);
    final first = tree.first.currentState!, second = tree.second.currentState!;
    first.open(position: const Offset(300, 80));
    await tester.pumpAndSettle();
    final nested = tree.nested.currentState!;
    nested.open(position: const Offset(500, 90));
    await tester.pumpAndSettle();
    expect(first.isOpen, isTrue);
    expect(nested.isOpen, isTrue);

    second.open(position: const Offset(300, 220));
    await tester.pump();
    expect(tree.changes, ['first:true', 'first:false', 'second:true']);
    expect(nested.animation, isNull);
    expect(first.animation, isNotNull, reason: '同级切换时允许旧分支播放退场');
    expect(tree.root.currentState!.isOpen, isTrue);
    expect(tree.bridge.currentState!.isOpen, isTrue);
    expect(second.isOpen, isTrue);

    tree.root.currentState!.close();
    expect(first.animation, isNull);
    expect(second.animation, isNull);
    expect(tree.changes, ['first:true', 'first:false', 'second:true', 'second:false']);
    await tester.pumpAndSettle();
    expect(find.byKey(_Tree.leaf), findsNothing);
  });

  testWidgets('独立根：组内按下与滚轮不关闭弹层，空白区按下关闭整组', (tester) async {
    final tree = _Tree();
    await tree.mount(tester, owned: true);
    tree.second.currentState!.open(position: const Offset(300, 220));
    await tester.pumpAndSettle();
    final inside = tester.getCenter(find.byKey(_Tree.leaf));
    await tester.tapAt(inside);
    await tester.sendEventToBinding(PointerScrollEvent(position: inside, scrollDelta: const Offset(0, 10)));
    await tester.pump();
    expect(tree.second.currentState!.isOpen, isTrue);
    expect(tree.root.currentState!.isOpen, isTrue);
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(tree.root.currentState!.isOpen, isFalse);
    expect(tree.second.currentState, isNull);
  });

  testWidgets('普通弹窗不中断整组的内部命中，换回直接子层后外部滚动仍关闭根层', (tester) async {
    final tree = _Tree();
    await tree.mount(tester);
    tree.second.currentState!.open(position: const Offset(300, 220));
    await tester.pumpAndSettle();
    final inside = tester.getCenter(find.byKey(_Tree.leaf));
    await tester.tapAt(inside);
    await tester.sendEventToBinding(PointerScrollEvent(position: inside, scrollDelta: const Offset(0, 10)));
    await tester.pump();
    expect(tree.second.currentState!.isOpen, isTrue);
    expect(tree.root.currentState!.isOpen, isTrue);

    tree.first.currentState!.open(position: const Offset(300, 80));
    await tester.pumpAndSettle();
    expect(tree.second.currentState!.isOpen, isFalse);
    expect(tree.first.currentState!.isOpen, isTrue);
    expect(tree.bridge.currentState!.isOpen, isTrue);
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(700, 500), scrollDelta: Offset(0, 10)));
    await tester.pumpAndSettle();
    expect(tree.root.currentState!.isOpen, isFalse);
    expect(tree.first.currentState, isNull);
    expect(tree.bridge.currentState, isNull);
  });
}
