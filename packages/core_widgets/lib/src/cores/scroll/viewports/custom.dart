part of '../viewport.dart';

/// 自定义正文保留普通盒约束，不接入混排索引，位移由正文自身投影。
final class CustomViewport extends _BoxViewport {
  CustomViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required this.crossOffset,
    required super.dragDevices,
    required super.clipBehavior,
    required super.hitTestBehavior,
    required this.onReplace,
    required Widget child,
    Widget? refresh,
  }) : super(children: [child, ?refresh]);

  final ScrollHostPosition? crossOffset;
  final VoidCallback onReplace;

  @override
  RenderCustomViewport createRenderObject(BuildContext context) => .new(this);

  @override
  void updateRenderObject(BuildContext context, RenderCustomViewport renderObject) => renderObject.update(this);
}

/// 仅提供宿主能力与刷新占位。正文可以在不触发布局祖先的情况下独立重排。
final class RenderCustomViewport extends _RenderBodyViewport<CustomViewport> {
  RenderCustomViewport(super.view);

  RenderBox? _root;
  RenderObject? _debugWriter;
  RenderObject? _nestedBody;
  bool _checkingBody = false;
  bool _submitted = false;

  /// 调试时验证实际发起布局的节点，不能用宿主自身是否正在布局作判断：
  /// 紧约束下的正文是独立重排边界。嵌套滚动区及刷新器不属于该提交者。
  bool get acceptsLayout {
    if (!attached || _root == null || _root != firstChild || !_root!.attached) return false;
    var valid = true;
    assert(() {
      final writer = RenderObject.debugActiveLayout;
      valid = false;
      if (writer == null || !writer.debugDoingThisLayout || RenderObject.debugCheckingIntrinsics) return true;
      for (RenderObject? node = writer; node != null && node != this; node = node.parent) {
        if (node is ScrollViewport) break;
        if (node != _root) continue;
        if (_debugWriter != writer && _debugWriter != null && _contains(_debugWriter!)) {
          throw FlutterError('Scroll.viewport 只能由一个正文布局提交尺寸：$_debugWriter 与 $writer。');
        }
        _debugWriter = writer;
        valid = true;
        break;
      }
      return true;
    }());
    return valid;
  }

  /// 记录主轴逻辑长度，在刷新间隙单独变化且正文跳过布局时仍能更新行程。
  void submit(Size viewport, Size content, Offset correction) {
    _trackBody();
    _submitted = true;
    _contentExtent = _main(content);
    final cross = _vertical ? viewport.width : viewport.height;
    final extent = _vertical ? content.width : content.height;
    _view.crossOffset?.applyDimensions(
      viewport: cross,
      max: math.max(0, extent - cross),
      correction: _vertical ? correction.dx : correction.dy,
    );
    _submitMain(_main(viewport), _vertical ? correction.dy : correction.dx);
  }

  /// 紧约束下的独立绘制边界可以自己换掉正文，外层不一定收到布局请求。
  /// 只有隔着这类代理的正文需要在已有帧结束时核对挂载；不主动请求滚动帧。
  void _trackBody() {
    RenderObject? body = _root;
    while (body is RenderRepaintBoundary) {
      body = body.child;
    }
    assert(() {
      body = _debugWriter;
      return true;
    }());
    // 新旧提交者在同一帧交接时，不能把上一份运动带到新窗口。
    if (_nestedBody != null && body != _nestedBody) _view.onReplace();
    _nestedBody = body == _root ? null : body;
    if (_checkingBody || _nestedBody == null) return;
    _checkingBody = true;
    WidgetsBinding.instance.addPostFrameCallback(_checkBody);
  }

  bool _contains(RenderObject body) {
    for (var node = body.parent; node != null; node = node.parent) {
      if (node == this) return true;
    }
    return false;
  }

  void _checkBody(Duration _) {
    _checkingBody = false;
    final body = _nestedBody;
    if (!attached || body == null) return;
    if (_contains(body)) {
      _checkingBody = true;
      WidgetsBinding.instance.addPostFrameCallback(_checkBody);
      return;
    }
    _nestedBody = null;
    _debugWriter = null;
    _contentExtent = 0;
    _view.onReplace();
    markNeedsLayout();
  }

  void _submitMain(double viewport, [double correction = 0]) => offset.applyDimensions(
    viewport: viewport,
    max: math.max(0, _contentExtent + _gap - viewport),
    correction: correction,
  );

  @override
  void update(CustomViewport view) {
    if (_view.crossOffset != view.crossOffset) markNeedsLayout();
    super.update(view);
  }

  @override
  double computeMinIntrinsicWidth(double height) => firstChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => firstChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => firstChild!.getMaxIntrinsicHeight(width);

  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final body = firstChild!;
    if (dry) return constraints.isTight ? constraints.smallest : body.getDryLayout(constraints);
    body.layout(constraints, parentUsesSize: true);
    return body.size;
  }

  @override
  void performLayout() {
    final changed = _root != firstChild;
    if (changed) {
      if (_root != null) _view.onReplace();
      _root = firstChild;
      _debugWriter = null;
      _nestedBody = null;
      _contentExtent = 0;
    }
    final refresh = _refresh;
    final gapChanged = _syncGap(refresh);
    _submitted = false;
    do {
      size = _measure(constraints, dry: false);
      refresh?.layout(BoxConstraints.tight(size));
      if (!_submitted && gapChanged && offset.hasDimensions) _submitMain(offset.viewportDimension);
    } while (_syncSelection());
    assert(() {
      if (changed && !_submitted) {
        debugPrint('Scroll.viewport 的正文 $_root 未在 performLayout 中调用 ScrollState.applyDimensions，当前无法滚动。');
      }
      return true;
    }());
  }

  @override
  RenderAbstractViewport? get _revealDelegate => switch (firstChild) {
    final RenderAbstractViewport viewport when viewport is! ScrollViewport => viewport,
    _ => null,
  };

  /// 只处理让位式刷新。不能再减一次正文已经使用的 offset2D。
  @override
  Offset get _origin => _vertical ? .new(0, _gap) : .new(offset.reversed ? -_gap : _gap, 0);
}
