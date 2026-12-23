part of 'index.dart';

const _grip = 5.0;

class _WindowLayer extends MultiChildRenderObjectWidget {
  const _WindowLayer({required this.controller, required this.windows, required super.children});

  final WinWindowController controller;
  final List<WinWindow> windows;

  @override
  _RenderWindows createRenderObject(BuildContext context) => _RenderWindows(controller, windows);

  @override
  void updateRenderObject(BuildContext context, _RenderWindows renderObject) {
    renderObject.update(controller, windows);
  }
}

class _WindowData extends ContainerBoxParentData<RenderBox> {}

class _RenderWindows extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _WindowData>, RenderBoxContainerDefaultsMixin<RenderBox, _WindowData> {
  _RenderWindows(this._controller, this._windows);

  WinWindowController _controller;
  List<WinWindow> _windows;
  final _children = <WinWindow, RenderBox>{};
  WinPlacement? _preview;

  void update(WinWindowController controller, List<WinWindow> windows) {
    if (_controller != controller) {
      if (attached) _controller._render = null;
      _controller = controller;
      if (attached) _bind();
    }
    _windows = windows;
    markNeedsLayout();
  }

  void _bind() {
    assert(_controller._render == null, '同一控制器只能挂载到一个窗口工作区');
    _controller._render = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bind();
  }

  @override
  void detach() {
    _controller._render = null;
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WindowData) child.parentData = _WindowData();
  }

  @override
  bool get isRepaintBoundary => true;

  // 缩放热区放在外侧，避免拦截内容区边缘的点击和滚动。
  Rect _outer(WinWindow window, Rect bounds) => window.placement == .floating ? bounds.inflate(_grip) : bounds;

  @override
  void performLayout() {
    size = constraints.biggest;
    _children.clear();
    var child = firstChild;
    for (final window in _windows) {
      _children[window] = child!;
      window._bounds = window._resolve(size);
      final outer = _outer(window, window.bounds);
      child.layout(BoxConstraints.tight(outer.size));
      final data = child.parentData! as _WindowData;
      data.offset = outer.topLeft;
      child = data.nextSibling;
    }
  }

  void updateBounds(WinWindow window) {
    final child = _children[window];
    if (child == null || !hasSize) return;
    final bounds = window._resolve(size);
    final previous = window.bounds;
    if (bounds == previous) return;
    window._bounds = bounds;
    if ((bounds.width - previous.width).abs() > 1e-9 || (bounds.height - previous.height).abs() > 1e-9) {
      markNeedsLayout();
      return;
    }
    // 仅平移，复用窗口图层。绘制、命中、坐标变换和语义共用这一份偏移。
    (child.parentData! as _WindowData).offset = _outer(window, bounds).topLeft;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void preview(WinPlacement? value) {
    if (_preview == value) return;
    _preview = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    if (_preview case final placement?) {
      final rect = _snapBounds(placement, size).shift(offset).deflate(4);
      context.canvas.drawRect(rect, Paint()..color = const Color(0x4078caff));
      context.canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xffbfe5ff)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
