import 'package:core_widgets/cores.dart' show StyleEngin, ThemeModeProvider;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 三份声明，一个叶子渲染对象。宿主只在对应输入改变时求值。
class _Slider extends LeafRenderObjectWidget {
  const _Slider();

  @override
  _Track createRenderObject(BuildContext context) => .new();
}

class _Track extends RenderBox implements MouseTrackerAnnotation {
  static const rail = Style(bgColor: .new(0xffdddddd), height: 4, onHover: .new(height: 8));
  static const bar = Style(
    bgColor: .new(0xff005599),
    onDark: .new(bgColor: .new(0xff66ccff)),
  );
  static const knob = Style(bgColor: .new(0xff222222), width: 12, onTap: .new(width: 20));

  final calls = [0, 0, 0];
  late ResolvedStyle _rail, _bar, _knob;
  Brightness _mode = .light;
  bool _hover = false;
  int? _pointer;
  double x = 40;

  _Track() {
    _rail = _resolve(0, rail);
    _bar = _resolve(1, bar);
    _knob = _resolve(2, knob);
  }

  ResolvedStyle _resolve(int index, Style style) {
    calls[index]++;
    return StyleEngin.resolveWith(
      style,
      brightness: _mode,
      breakpointWidth: 800,
      hovered: _hover,
      pressed: _pointer != null,
    );
  }

  double get thickness => _rail.box.height!.pxPart;
  double get diameter => _knob.box.width!.pxPart;
  Color get progress => _bar.box.bgColor!;

  void setMode(Brightness value) {
    if (_mode == value) return;
    _mode = value;
    _bar = _resolve(1, bar);
    markNeedsPaint();
  }

  void _setHover(bool value) {
    if (_hover == value) return;
    _hover = value;
    _rail = _resolve(0, rail);
    markNeedsPaint();
  }

  @override
  bool get validForMouseTracker => attached;
  @override
  MouseCursor get cursor => SystemMouseCursors.click;
  @override
  PointerEnterEventListener get onEnter =>
      (_) => _setHover(true);
  @override
  PointerExitEventListener get onExit =>
      (_) => _setHover(false);

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is PointerDownEvent && _pointer == null) {
      _pointer = event.pointer;
      _knob = _resolve(2, knob);
    } else if (event.pointer != _pointer) {
      return;
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointer = null;
      _knob = _resolve(2, knob);
    }
    x = event.localPosition.dx.clamp(0, size.width);
    markNeedsPaint();
  }

  @override
  void performLayout() => size = constraints.constrain(const .new(240, 36));

  @override
  void paint(PaintingContext context, Offset offset) {
    final y = offset.dy + size.height / 2;
    final top = y - thickness / 2;
    final paint = Paint();
    context.canvas
      ..drawRect(.fromLTWH(offset.dx, top, size.width, thickness), paint..color = _rail.box.bgColor!)
      ..drawRect(.fromLTWH(offset.dx, top, x, thickness), paint..color = progress)
      ..drawCircle(.new(offset.dx + x, y), diameter / 2, paint..color = _knob.box.bgColor!);
  }
}

void main() {
  testWidgets('自绘 Slider：进入只改轨道，按压只改滑块，连续移动 100 次无需再解析', (tester) async {
    await tester.pumpWidget(const Center(child: _Slider()));
    final slider = find.byType(_Slider);
    final node = tester.renderObject<_Track>(slider);
    expect(node.calls, [1, 1, 1]);
    expect(node.thickness, 4);
    expect(node.diameter, 12);
    expect(node.progress, const Color(0xff005599));
    node.visitChildren((_) => fail('自绘节点不能创建绘制子树'));
    final original = node._bar;
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: .zero);
    final origin = tester.getTopLeft(slider) + const Offset(20, 18);
    await mouse.moveTo(origin);
    await tester.pump();
    expect(node.thickness, 8);
    expect(node.calls, [2, 1, 1]);
    expect(node._bar, same(original));
    await mouse.down(origin);
    await tester.pump();
    expect(node.diameter, 20);
    expect(node.calls, [2, 1, 2]);
    final dragged = node._knob;
    for (var i = 1; i <= 100; i++) {
      await mouse.moveTo(origin + Offset(i.toDouble(), 0));
      await tester.pump();
    }
    expect(node.x, 120);
    expect(node.calls, [2, 1, 2]);
    expect(node._knob, same(dragged));
    await mouse.up();
    await tester.pump();
    expect(node.diameter, 12);
    expect(node.calls, [2, 1, 3]);
    node.setMode(.dark);
    await tester.pump();
    expect(node.thickness, 8);
    expect(node.diameter, 12);
    expect(node.progress, const Color(0xff66ccff));
    expect(node.calls, [2, 2, 3]);
    expect(
      slider,
      paints
        ..rect()
        ..rect(color: node.progress)
        ..circle(radius: 6),
    );
    final result = node._bar;
    await mouse.removePointer();
    await tester.pumpWidget(
      ThemeModeProvider(
        data: const .new(brightness: .dark),
        child: Builder(
          builder: (context) {
            expect(StyleEngin.resolve(context, _Track.bar), result);
            return const SizedBox();
          },
        ),
      ),
    );
  });
}
