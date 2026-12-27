import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// 可缩放的照片、图纸和文档视口。在有界区域中等比居中，不会把小图强行放大。
///
/// 滚轮或双指以指针为中心缩放，双击在适应与原大之间切换；放大后可拖动。
/// [contentSize] 描述原始逻辑尺寸。[child] 会按适应视口的尺寸布局，缩放仅改变绘制与命中。
/// 换文档时可用不同的 key 重建，或通过 [WinZoomViewState.reset] 回到居中状态。
class const WinZoomView({
  super.key,
  required final Size contentSize,
  required final Widget child,

  /// 相对于适应视口的最大倍数。
  final double maxZoom = 16,

  /// 只在用户或外部命令改变倍数时调用；平移不会重复通知。
  final ValueChanged<double>? onZoomChanged,
}) extends StatefulWidget {
  this : assert(maxZoom >= 1 && maxZoom < double.infinity);

  @override
  State<WinZoomView> createState() => WinZoomViewState();
}

/// 可通过 GlobalKey 将工具栏、快捷键和滑块接到同一缩放状态。
class WinZoomViewState extends State<WinZoomView> {
  Size _view = Size.zero, _fit = Size.zero;
  double _zoom = 1, _gestureScale = 1;
  Offset _offset = Offset.zero, _focal = Offset.zero, _doubleTap = Offset.zero;
  bool _dragging = false;

  /// 当前倍数，1 表示适应可用空间。
  double get zoom => _zoom;

  /// 原始逻辑尺寸对应的倍数。很大的文档仍受 [WinZoomView.maxZoom] 限制。
  double get actualZoom => _fit.isEmpty ? 1 : (widget.contentSize.width / _fit.width).clamp(1, widget.maxZoom);

  /// 把指定位置下的内容留在原地，只有触及边界时才重新居中。
  void zoomTo(double value, {Offset? focalPoint}) {
    if (!value.isFinite || _view.isEmpty) return;
    final point = focalPoint ?? _view.center(Offset.zero);
    _transform(value, point, point);
  }

  /// 回到适应视口的初始位置。
  void reset() => zoomTo(1);

  Offset _limit(Offset offset, double scale) {
    final x = math.max(0.0, (_fit.width * scale - _view.width) / 2);
    final y = math.max(0.0, (_fit.height * scale - _view.height) / 2);
    return Offset(offset.dx.clamp(-x, x), offset.dy.clamp(-y, y));
  }

  void _transform(double target, Offset from, Offset to) {
    final value = target.clamp(1.0, widget.maxZoom);
    final center = _view.center(Offset.zero);
    final offset = _limit(to - center - (from - center - _offset) * (value / _zoom), value);
    final changed = value != _zoom;
    if (!changed && offset == _offset) return;
    setState(() {
      _zoom = value;
      _offset = offset;
    });
    if (changed) widget.onZoomChanged?.call(value);
  }

  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!mounted) return;
      final factor = math.exp(-event.scrollDelta.dy.clamp(-600, 600) / 400);
      zoomTo(_zoom * factor, focalPoint: event.localPosition);
    });
  }

  void _layout(Size view) {
    final original = widget.contentSize;
    final scale = math.min(1.0, math.min(view.width / original.width, view.height / original.height));
    final fit = original * scale;
    // 拖动边框时保持中心所指向的归一化位置，不把旧窗口的偏移量直接套到新窗口。
    if (!_fit.isEmpty) {
      _offset = Offset(_offset.dx * fit.width / _fit.width, _offset.dy * fit.height / _fit.height);
    }
    _fit = fit;
    _view = view;
    _zoom = math.min(_zoom, widget.maxZoom);
    _offset = _limit(_offset, _zoom);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      assert(widget.contentSize.isFinite && !widget.contentSize.isEmpty);
      assert(constraints.hasBoundedWidth && constraints.hasBoundedHeight);
      _layout(constraints.biggest);
      if (_view.isEmpty) return const SizedBox.shrink();
      return Semantics(
        value: '${(_zoom * 100).round()}%',
        increasedValue: _zoom < widget.maxZoom ? '${(math.min(_zoom * 1.25, widget.maxZoom) * 100).round()}%' : null,
        decreasedValue: _zoom > 1 ? '${(math.max(_zoom / 1.25, 1) * 100).round()}%' : null,
        onIncrease: _zoom < widget.maxZoom ? () => zoomTo(_zoom * 1.25) : null,
        onDecrease: _zoom > 1 ? () => zoomTo(_zoom / 1.25) : null,
        child: MouseRegion(
          cursor: _zoom <= 1
              ? SystemMouseCursors.basic
              : _dragging
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          child: Listener(
            onPointerSignal: _wheel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTapDown: (e) => _doubleTap = e.localPosition,
              onDoubleTap: () => zoomTo(
                _zoom > 1
                    ? 1
                    : actualZoom == 1
                    ? 2
                    : actualZoom,
                focalPoint: _doubleTap,
              ),
              onScaleStart: (e) {
                _focal = e.localFocalPoint;
                _gestureScale = 1;
                setState(() => _dragging = true);
              },
              onScaleUpdate: (e) {
                if (e.scale <= 0 || !e.scale.isFinite) return;
                _transform(_zoom * (e.scale / _gestureScale), _focal, e.localFocalPoint);
                _gestureScale = e.scale;
                _focal = e.localFocalPoint;
              },
              onScaleEnd: (_) => setState(() => _dragging = false),
              child: ClipRect(
                child: Center(
                  child: Transform.translate(
                    offset: _offset,
                    child: Transform.scale(
                      scale: _zoom,
                      child: RepaintBoundary(
                        child: SizedBox.fromSize(size: _fit, child: widget.child),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
