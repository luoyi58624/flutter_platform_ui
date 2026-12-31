import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/rendering.dart' show RenderConstrainedBox;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('普通 RenderBox 可以独立绑定、解绑，不允许重复占用', () {
    final render = RenderConstrainedBox(additionalConstraints: .tight(const .new(1, 1)));
    addTearDown(render.dispose);
    final dispatcher = EventEngin(render, null);
    addTearDown(dispatcher.dispose);
    expect(EventEngin.of(render), same(dispatcher));
    expect(() => EventEngin(render, null), throwsStateError);
  });

  test('只有公开入口：通过真实命中表收按压和取消，手工转交键盘，销毁后不再接收', () async {
    final binding = EventEngin.ensureInitialized();
    final key = GlobalKey();
    runApp(
      EventEngin.root(
        child: Center(
          child: ColoredBox(key: key, color: const .new(0xffabcdef), child: const SizedBox(width: 80, height: 48)),
        ),
      ),
    );
    await binding.endOfFrame;
    await binding.endOfFrame;
    final target = key.currentContext!.findRenderObject()! as RenderBox;
    final center = target.localToGlobal(target.size.center(.zero));
    final presses = <bool>[], points = <Offset>[];
    var taps = 0, cancels = 0;
    final input = EventEngin(
      target,
      .new(
        config: const .new(keyboardActivation: .button),
        onPointerDown: (event) => points.add(event.localPosition),
        onTap: (_) => taps++,
        onTapCancel: (_) => cancels++,
      ),
    )..onTapChanged = presses.add;
    addTearDown(input.dispose);
    void down(int id) => binding.handlePointerEvent(PointerDownEvent(pointer: id, kind: .mouse, position: center));
    void up(int id) => binding.handlePointerEvent(PointerUpEvent(pointer: id, kind: .mouse, position: center));
    down(1);
    expect(input.pressVisible, isTrue);
    up(1);
    down(2);
    binding.handlePointerEvent(PointerCancelEvent(pointer: 2, kind: .mouse, position: center));
    expect(points, [const Offset(40, 24), const Offset(40, 24)]);
    expect((taps, cancels), (1, 1));
    expect(presses, [true, false, true, false]);

    input.notifyKeyEvent(const KeyDownEvent(physicalKey: .space, logicalKey: .space, timeStamp: .zero));
    expect(input.pressVisible, isTrue);
    expect(taps, 1);
    input.notifyKeyEvent(const KeyUpEvent(physicalKey: .space, logicalKey: .space, timeStamp: .new(milliseconds: 16)));
    expect(taps, 2);
    expect(input.pressVisible, isFalse);
    down(3);
    input.dispose();
    expect(EventEngin.of(target), isNull);
    up(3);
    down(4);
    up(4);
    expect(taps, 2);
    expect(points, hasLength(3));
    expect(() => input.attach(), throwsStateError);
    runApp(const SizedBox.shrink());
    await binding.endOfFrame;
  });
}
