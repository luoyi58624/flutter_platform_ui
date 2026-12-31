part of '../element/element.dart';

// 独立 Element 才能在退出文本时撤掉 Flutter 的继承依赖；不增加布局或绘制节点。
class _TextEnvironment extends Widget {
  _TextEnvironment(this.engine, this.host) : isIcon = engine.isIcon;

  final TextEngine engine;
  final DivElement host;
  final bool isIcon;

  @override
  Element createElement() => _TextEnvironmentElement(this);
}

class _TextEnvironmentElement extends Element {
  _TextEnvironmentElement(_TextEnvironment super.widget);

  _TextEnvironment get _configuration => widget as _TextEnvironment;

  // 文本本来就需要可撤销的环境依赖。同一节点管理行内插槽，不为每行再分配绑定对象。
  List<Element> _children = const [];
  Set<Element>? _forgottenChildren;

  void _updateSpans() {
    final spans = _configuration.engine.widgetSpans;
    if (_children.isEmpty && spans.isEmpty) return;
    _children = updateChildren(_children, [
      for (final span in spans) _inlineChild(span.child),
    ], forgottenChildren: _forgottenChildren);
    _forgottenChildren?.clear();
  }

  Widget _inlineChild(Widget child) {
    assert(() {
      if (child is! ParentDataWidget) return true;
      throw FlutterError(
        'Div 的内联内容不接受 Flutter ParentDataWidget (${child.runtimeType})。\n'
        'Positioned 应直接放在配套的 Stack 中，Expanded、Flexible、Spacer 应直接放在 Flex 中。',
      );
    }());
    final wrapped = _configuration.host._wrapFocusChild(child);
    final key = child.key == null ? null : ValueKey(child.key);
    if (child is! Div && getElementForInheritedWidgetOfExactType<BuildLifetime>() == null) {
      return BuildLifetime(key: key, child: wrapped);
    }
    return identical(wrapped, child) || key == null ? wrapped : KeyedSubtree(key: key, child: wrapped);
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    final forgotten = _forgottenChildren;
    for (final child in _children) {
      if (forgotten == null || !forgotten.contains(child)) visitor(child);
    }
  }

  @override
  void forgetChild(Element child) {
    assert(_children.contains(child));
    var forgotten = _forgottenChildren;
    if (forgotten == null) {
      assert(++BenchmarkProbe.forgottenChildrenAllocCount > 0);
      forgotten = _forgottenChildren = <Element>{};
    }
    forgotten.add(child);
    _children = List<Element>.of(_children)..remove(child);
    super.forgetChild(child);
  }

  @override
  void unmount() {
    super.unmount();
    _children = const [];
    _forgottenChildren = null;
  }

  bool _debugBuilding = false;

  @override
  bool get debugDoingBuild => _debugBuilding;

  // 环境与文本共用宿主，仅为上下文和检查器提供观测入口，不承担渲染对象的挂卸。
  @override
  RenderObject? get renderObject => mounted ? _configuration.host.renderObject : null;

  @override
  Element? get renderObjectAttachingChild => null;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    rebuild(force: true);
  }

  @override
  void update(covariant _TextEnvironment newWidget) {
    super.update(newWidget);
    rebuild(force: true);
  }

  @override
  void activate() {
    super.activate();
    markNeedsBuild();
  }

  @override
  void performRebuild() {
    assert(() {
      _debugBuilding = true;
      return true;
    }());
    try {
      _updateEnvironment();
    } finally {
      assert(() {
        _debugBuilding = false;
        return true;
      }());
      super.performRebuild();
    }
  }

  void _updateEnvironment() {
    final engine = _configuration.engine;
    engine.updateEnvironment((
      direction: Directionality.maybeOf(this) ?? TextDirection.ltr,
      locale: engine.isIcon ? null : Localizations.maybeLocaleOf(this),
      textHeightBehavior: engine.isIcon ? null : DefaultTextHeightBehavior.maybeOf(this),
      textScaler: engine.isIcon ? TextScaler.noScaling : MediaQuery.maybeTextScalerOf(this) ?? TextScaler.noScaling,
      accessibility: engine.isIcon
          ? defaultTextAccessibility
          : (
              bold: MediaQuery.boldTextOf(this),
              lineHeight: MediaQuery.maybeLineHeightScaleFactorOverrideOf(this),
              letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(this),
              wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(this),
            ),
    ));
  }
}
