import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widget_previews.dart' show Preview;

/// Zoom a custom viewport around the first visible cell.
@Preview(name: 'Zoomable board', group: 'Scroll', size: .new(640, 592))
Widget scrollBoard() => const Center(child: ScrollBoard());

/// A zoomable board with one interactive child, not a widget per cell.
class ScrollBoard extends StatefulWidget {
  const ScrollBoard({super.key});

  @override
  State<ScrollBoard> createState() => _ScrollBoardState();
}

class _ScrollBoardState extends State<ScrollBoard> {
  double _pitch = 40;

  // #region usage
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    height: 544,
    child: Scroll.viewport(
      scrollAxis: null,
      viewportBuilder: (context, state) => _Board(
        scroll: state,
        pitch: _pitch,
        child: Div(
          style: const .new(
            alignment: .center,
            bgColor: .new(0xff087565),
            color: .new(0xffffffff),
          ),
          event: .new(onTap: (_) => state.scrollTo(x: 0, y: 0)),
          child: 'C4',
        ),
      ),
      builder: (context, viewport) => Column(
        children: [
          Div(
            style: const .new(height: 44, alignment: .center),
            event: .new(
              onTap: (_) => setState(() => _pitch = _pitch == 40 ? 60 : 40),
            ),
            child: _pitch == 40 ? 'Zoom in' : 'Zoom out',
          ),
          Expanded(child: viewport),
        ],
      ),
    ),
  );
  // #endregion usage
}

// #region binding
class _Board extends SingleChildRenderObjectWidget {
  const _Board({
    required this.scroll,
    required this.pitch,
    required super.child,
  });

  final ScrollState scroll;
  final double pitch;

  @override
  _BoardBox createRenderObject(BuildContext context) =>
      _BoardBox(scroll, pitch);

  @override
  void updateRenderObject(BuildContext context, _BoardBox renderObject) {
    renderObject.configure(scroll, pitch);
  }
}

/// Only the visible cells are painted. The label shares their projection.
class _BoardBox extends RenderProxyBox {
  _BoardBox(this._scroll, this._pitch) {
    _axes = _directions;
  }

  ScrollState _scroll;
  double _pitch;
  double? _lastPitch;
  ValueListenable<Offset>? _signals;
  late (Axis, AxisDirection?, AxisDirection?) _axes;
  (Axis, AxisDirection?, AxisDirection?) get _directions => (
    _scroll.axis,
    _scroll.axisDirectionOf(.horizontal),
    _scroll.axisDirectionOf(.vertical),
  );

  void configure(ScrollState scroll, double pitch) {
    final changed = scroll != _scroll;
    _scroll = scroll;
    if (!changed && _pitch == pitch && _axes == _directions) return;
    if (changed || _axes != _directions) _lastPitch = null;
    if (changed && attached) _listen(scroll.offset2DListenable);
    _axes = _directions;
    _pitch = pitch;
    markNeedsLayout();
  }

  void _listen(ValueListenable<Offset>? signals) {
    _signals?.removeListener(_move);
    _signals = signals;
    signals?.addListener(_move);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen(_scroll.offset2DListenable);
  }

  @override
  void detach() {
    _listen(null);
    super.detach();
  }

  @override
  void dispose() {
    _listen(null);
    super.dispose();
  }
  // #endregion binding

  // #region layout
  Size get _content => .new(20 * _pitch, 45 * _pitch);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_content);

  @override
  void performLayout() {
    size = constraints.constrain(_content);
    child!.layout(BoxConstraints.tight(.square(_pitch)));

    // Keep the same fractional cell at the reading edge after zooming.
    final before = _scroll.offset2D;
    final old = _lastPitch;
    _lastPitch = _pitch;
    final stable = _scroll.applyDimensions(
      viewportSize: size,
      contentSize: _content,
      correction: old == null ? .zero : before * (_pitch / old - 1),
    );
    // Our content size is independent of the selected window.
    _project(stable ? before : _scroll.offset2D);
  }

  void _move() {
    if (!hasSize) return;
    _project(_scroll.offset2D);
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  Offset _origin = .zero;
  Rect _visible = .zero;

  /// Map logical scroll distances to the physical top left of the board.
  void _project(Offset pixels) {
    final x = _axes.$2 == .left
        ? size.width - _content.width + pixels.dx
        : -pixels.dx;
    final y = _axes.$3 == .up
        ? size.height - _content.height + pixels.dy
        : -pixels.dy;
    _origin = .new(x, y);
    _visible = (-_origin & size).intersect(Offset.zero & _content);
  }
  // #endregion layout

  // #region paint
  Offset get _label =>
      _origin +
      Offset(
        _axes.$2 == .left ? _content.width - 3 * _pitch : 2 * _pitch,
        _axes.$3 == .up ? _content.height - 4 * _pitch : 3 * _pitch,
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_visible.isEmpty) return;
    final start = offset + _origin;
    final cell = Paint();
    final endRow = (_visible.bottom / _pitch).ceil();
    final endColumn = (_visible.right / _pitch).ceil();
    for (var row = (_visible.top / _pitch).floor(); row < endRow; row++) {
      for (var col = (_visible.left / _pitch).floor(); col < endColumn; col++) {
        cell.color = (row + col).isEven
            ? const .new(0xffdceeff)
            : const .new(0xfff0f7ff);
        final point = start + Offset(col * _pitch, row * _pitch);
        context.canvas.drawRect(point & Size.square(_pitch), cell);
      }
    }
    context.paintChild(child!, offset + _label);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _label,
        position: position,
        hitTest: (result, point) => child!.hitTest(result, position: point),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final delta = _label;
    transform.translateByDouble(delta.dx, delta.dy, 0, 1);
  }
  // #endregion paint
}
