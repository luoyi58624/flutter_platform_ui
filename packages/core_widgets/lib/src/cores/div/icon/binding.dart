part of 'engine.dart';

/// 仅占位或失败时挂载调用方提供的 Widget。正常绘制没有子元素，也不监听样式。
final class _IconBinding implements ContentElementBinding {
  _IconBinding(this._host, this._engine);

  final ContentElementHost _host;
  final IconEngine _engine;
  Element? _child;
  Widget? _mountedFallback;

  void syncFallback() {
    if (_mountedFallback != _engine._fallback) _host.markContentNeedsBuild();
  }

  @override
  void update() {
    final child = _engine._fallback;
    _mountedFallback = child;
    if (child == null && _child == null) return;
    _child = _host.updateContentChild(
      _child,
      child == null ? null : StyleDependencyScope(host: _host.renderDiv, child: _host.wrapFocusChild(child)),
      null,
    );
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    final child = _child;
    if (child != null) visitor(child);
  }

  @override
  bool forgetChild(Element child) {
    if (child != _child) return false;
    _child = null;
    _mountedFallback = null;
    return true;
  }

  @override
  void dispose({bool unmounting = false}) {
    if (!unmounting && _child != null) _host.updateContentChild(_child, null, null);
    _child = null;
    _mountedFallback = null;
  }
}
