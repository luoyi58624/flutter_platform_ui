import 'package:core_widgets/cores.dart' show DivElement, EventEngin, RenderDiv, StyleEngin;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 只负责把现成的手工盒插入树；没有 DivElement、事件适配器或辅助 RenderBox。
class _Slot extends LeafRenderObjectWidget {
  const _Slot(this.box);

  final RenderDiv box;

  @override
  RenderDiv createRenderObject(BuildContext context) => box;
}

void main() {
  test('三个公开入口独立组合：真实悬停、按压、点击和解绑，不创建 Div', () async {
    const base = Color(0xff409eff), hover = Color(0xff79bbff), active = Color(0xff337ecc);
    final binding = EventEngin.ensureInitialized();
    late final StyleEngin style;
    late final RenderDiv box;
    late final EventEngin input;
    var taps = 0;
    runApp(
      EventEngin.root(
        child: Center(
          child: Builder(
            builder: (context) {
              style = StyleEngin(
                context,
                const .new(
                  width: 100,
                  height: 40,
                  bgColor: base,
                  onHover: .new(bgColor: hover),
                  onTap: .new(bgColor: active),
                ),
              );
              box = RenderDiv.resolved(style.value, child: 'btn');
              style.onChanged = box.applyStyle;
              input = EventEngin(box, .new(onTap: (_) => taps++))
                ..onTapChanged = (value) => style.setStates(pressed: value);
              return MouseRegion(
                onEnter: (_) => style.setStates(hovered: true),
                onExit: (_) => style.setStates(hovered: false),
                child: _Slot(box),
              );
            },
          ),
        ),
      ),
    );
    await binding.endOfFrame;
    await binding.endOfFrame;
    expect(DivElement.from(box), isNull);
    expect(EventEngin.of(box), same(input));
    expect(box.committedResolvedStyle.box.bgColor, base);
    final center = box.localToGlobal(box.size.center(.zero));
    binding.handlePointerEvent(const PointerAddedEvent(kind: .mouse));
    binding.handlePointerEvent(PointerHoverEvent(kind: .mouse, position: center));
    expect(box.committedResolvedStyle.box.bgColor, hover);
    binding.handlePointerEvent(PointerDownEvent(pointer: 1, kind: .mouse, position: center));
    expect(box.committedResolvedStyle.box.bgColor, active);
    binding.handlePointerEvent(PointerUpEvent(pointer: 1, kind: .mouse, position: center));
    expect(taps, 1);
    expect(box.committedResolvedStyle.box.bgColor, hover);
    binding.handlePointerEvent(const PointerRemovedEvent(kind: .mouse));
    expect(box.committedResolvedStyle.box.bgColor, base);
    input.dispose();
    style.onChanged = null;
    expect(EventEngin.of(box), isNull);
    runApp(const SizedBox.shrink());
    await binding.endOfFrame;
  });
}
