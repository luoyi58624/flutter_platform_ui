import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show StackParentData;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

Widget _app(Widget child) {
  return Directionality(
    textDirection: .ltr,
    child: TestFrame(alignment: .topLeft, child: child),
  );
}

Widget _target(String tag, List<String> log) {
  return Div(
    key: ValueKey(tag),
    style: const Style(width: 40, height: 40),
    event: Event(onTap: (_) => log.add(tag)),
  );
}

class _LayoutProbe extends LeafRenderObjectWidget {
  const _LayoutProbe({super.key});

  @override
  _RenderLayoutProbe createRenderObject(BuildContext context) => _RenderLayoutProbe();
}

class _RenderLayoutProbe extends RenderBox {
  int layoutCount = 0;

  @override
  void performLayout() {
    layoutCount++;
    size = constraints.constrain(const Size.square(40));
  }
}

class _ZFixture extends StatefulWidget {
  const _ZFixture({super.key});

  @override
  State<_ZFixture> createState() => _ZFixtureState();
}

class _ZFixtureState extends State<_ZFixture> {
  int relativeZ = 0;
  int absoluteZ = 0;

  void updateZ({required int relative, required int absolute}) {
    setState(() {
      relativeZ = relative;
      absoluteZ = absolute;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.relative(
          zIndex: relativeZ,
          child: const _LayoutProbe(key: ValueKey('relative')),
        ),
        Positioned(
          left: 0,
          top: 0,
          zIndex: absoluteZ,
          child: const _LayoutProbe(key: ValueKey('absolute')),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('同一子项切换绝对、相对、填充和仅层级定位，清除旧约束并保留节点', (tester) async {
    final child = TestBox(width: 30, height: 20);
    RenderBox? previous;
    Future<void> check(Positioned item, Rect expected) async {
      final stack = Stack(alignment: .center, children: [item]);
      await tester.pumpWidget(_app(TestBox(width: 100, height: 80, child: stack)));
      final render = tester.renderObject<RenderBox>(find.byWidget(child));
      if (previous != null) expect(render, same(previous));
      previous = render;
      expect(tester.getRect(find.byWidget(child)), expected);
    }

    await check(Positioned(left: '10%', top: 4, width: 60, child: child), Rect.fromLTWH(10, 4, 60, 20));
    await check(Positioned.relative(offset: Offset(5, -3), child: child), Rect.fromLTWH(40, 27, 30, 20));
    await check(Positioned.fill(left: 8, child: child), Rect.fromLTWH(8, 0, 92, 80));
    await check(Positioned(zIndex: 2, child: child), Rect.fromLTWH(35, 30, 30, 20));
    await check(Positioned.relative(offset: Offset(-5, 3), child: child), Rect.fromLTWH(30, 33, 30, 20));
    await check(Positioned(right: 10, bottom: 6, child: child), Rect.fromLTWH(60, 54, 30, 20));
  });

  testWidgets('relative item 保留自然槽位，offset 只改变最终几何', (tester) async {
    await tester.pumpWidget(
      _app(
        const Stack(
          children: [Positioned.relative(offset: Offset(50, 12), child: TestBox(width: 30, height: 20))],
        ),
      ),
    );

    final stack = tester.renderObject<RenderBox>(find.byType(Stack));
    final child = tester.renderObject<RenderBox>(find.byType(TestBox));
    expect(stack.size, const Size(30, 20), reason: 'relative offset 不得扩大自然槽位或改变 Stack 定尺');
    expect((child.parentData! as StackParentData).offset, const Offset(50, 12));
  });

  testWidgets('relative 偏移不扩大 Stack 的命中范围，只有相交部分可点', (tester) async {
    for (final clip in [Clip.none, Clip.hardEdge]) {
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          Stack(
            clipBehavior: clip,
            children: [Positioned.relative(offset: const .new(30, 0), child: _target('relative', log))],
          ),
        ),
      );
      // Stack 占 [0, 40)，子项偏移后占 [30, 70)。
      await tester.tapAt(const .new(50, 10));
      expect(log, isEmpty, reason: '$clip');
      await tester.tapAt(const .new(35, 10));
      expect(log, ['relative'], reason: '$clip');
    }
  });

  testWidgets('relative 与 absolute 的动态 zIndex 都不触发 child layout', (tester) async {
    final key = GlobalKey<_ZFixtureState>();
    await tester.pumpWidget(_app(_ZFixture(key: key)));
    final relative = tester.renderObject<_RenderLayoutProbe>(find.byKey(const ValueKey('relative')));
    final absolute = tester.renderObject<_RenderLayoutProbe>(find.byKey(const ValueKey('absolute')));
    final relativeLayouts = relative.layoutCount;
    final absoluteLayouts = absolute.layoutCount;

    key.currentState!.updateZ(relative: 5, absolute: -2);
    await tester.pump();

    expect(relative.layoutCount, relativeLayouts);
    expect(absolute.layoutCount, absoluteLayouts);
  });

  testWidgets('nested Stack 是独立 stacking context，内层高 z 不逃出外层', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Positioned.relative(
              child: Stack(children: [Positioned.relative(zIndex: 1000, child: _target('inner-high', log))]),
            ),
            Positioned.relative(zIndex: 1, child: _target('outer-top', log)),
          ],
        ),
      ),
    );

    await tester.tapAt(const Offset(20, 20));
    expect(log, ['outer-top']);
  });

  testWidgets('relative zIndex 与 plain/absolute child 共用同一 paint order', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Positioned.relative(zIndex: 3, child: _target('relative', log)),
            _target('plain', log),
            Positioned(left: 0, top: 0, zIndex: 2, child: _target('absolute', log)),
          ],
        ),
      ),
    );

    await tester.tapAt(const Offset(20, 20));
    expect(log, ['relative']);
  });
}
