part of '../viewport.dart';

/// 自定义正文保留普通盒约束，不接入混排索引，位移由正文自身投影。
final class CustomViewport extends _BoxViewport {
  CustomViewport({
    super.key,
    required super.config,
    required this.onReplace,
    required this.onUnmount,
    required Widget child,
    Widget? refresh,
  }) : super(children: [child, ?refresh]);

  final VoidCallback onReplace, onUnmount;

  @override
  RenderCustomViewport createRenderObject(BuildContext context) => .new(this);

  /// GlobalKey 移接时也会 detach，只有永久卸载才需要宿主复核窗口是否消失。
  @override
  void didUnmountRenderObject(RenderCustomViewport renderObject) {
    WidgetsBinding.instance.addPostFrameCallback((_) => onUnmount());
  }
}

/// 仅提供宿主能力与刷新占位。正文可以在不触发布局祖先的情况下独立重排。
final class RenderCustomViewport extends _RenderBodyViewport<CustomViewport> {
  RenderCustomViewport(super.view);

  RenderBox? _root;
  RenderObject? _writer;
  bool _checkingBody = false;
  bool _submitted = false;

  /// 自定义正文自行投影，宿主只需随副轴位移更新端点上的读屏动作。
  @override
  void _onCross() => markNeedsSemanticsUpdate();

  /// 调试时验证实际发起布局的节点，不能用宿主自身是否正在布局作判断：
  /// 紧约束下的正文是独立重排边界。嵌套滚动区及刷新器不属于该提交者。
  bool get acceptsLayout {
    if (!attached || _root != firstChild || _root?.attached != true) return false;
    var valid = true;
    assert(() {
      final writer = RenderObject.debugActiveLayout;
      valid =
          writer != null && writer.debugDoingThisLayout && !RenderObject.debugCheckingIntrinsics && _contains(writer);
      if (valid && _writer != null && _writer != writer && _contains(_writer!)) {
        throw FlutterError('Scroll.viewport 只能由一个正文布局提交尺寸：$_writer 与 $writer。');
      }
      return true;
    }());
    return valid;
  }

  /// 新旧提交者在同一帧交接时，不把上一份运动带到新窗口。
  void submit(Size viewport, Size content, Offset correction) {
    final writer = RenderObject.debugActiveLayout ?? _bodyRoot;
    if (_writer != null && _writer != writer) _view.onReplace();
    _writer = writer;
    _watchBody();
    _submitted = true;
    _submit(viewport, content, correction);
  }

  /// 绘制边界不拥有行程；同一个正文移入、移出边界时可能完全跳过布局。
  RenderObject? get _bodyRoot {
    RenderObject? body = firstChild;
    while (body is RenderRepaintBoundary) {
      body = body.child;
    }
    return body;
  }

  /// 正文根可能是代理；换过绘制边界后，仍在同一正文树内的提交者可以复用。
  bool _contains(RenderObject body) {
    for (RenderObject? node = body; node != null && node is! ScrollViewport; node = node.parent) {
      if (node == _root) return true;
    }
    return false;
  }

  void _resetBody() {
    _writer = null;
    _contentExtent = 0;
    _view.onReplace();
  }

  /// 紧约束下的独立绘制边界可以自己换掉正文，外层不一定收到布局请求。
  /// 只有隔着这类代理的正文需要在已有帧结束时核对挂载；不主动请求滚动帧。
  void _watchBody() {
    if (_checkingBody || _writer == null || _writer == _root) return;
    _checkingBody = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkingBody = false;
      if (!attached || _writer == null) return;
      if (_contains(_writer!)) {
        _watchBody();
      } else {
        _resetBody();
        markNeedsLayout();
      }
    });
  }

  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    if (dry) return constraints.isTight ? constraints.smallest : firstChild!.getDryLayout(constraints);
    return ChildLayoutHelper.layoutChild(firstChild!, constraints);
  }

  @override
  void _afterLayout(bool gapChanged) {
    if (!_submitted && gapChanged && offset.hasDimensions) _submitMain(offset.viewportDimension);
  }

  @override
  void performLayout() {
    final changed = _root != firstChild;
    if (changed) {
      final previous = _writer ?? _root;
      _root = firstChild;
      if (previous != null && !_contains(previous)) _resetBody();
      _watchBody();
    }
    _submitted = false;
    super.performLayout();
    assert(() {
      if (changed && !_submitted && !offset.hasDimensions) {
        debugPrint('Scroll.viewport 的正文 $_root 未在 performLayout 中调用 ScrollState.applyDimensions，当前无法滚动。');
      }
      return true;
    }());
  }

  /// 只处理让位式刷新。不能再减一次正文已经使用的 offset2D。
  @override
  Offset get _origin => _vertical ? .new(0, _gap) : .new(offset.reversed ? -_gap : _gap, 0);
}
