part of 'element.dart';

/// 子内容与 Flutter 插槽。普通文本和图标不分配独立的绑定对象。
extension _DivContent on DivElement {
  /// 只在进入普通 Flutter 子树时提供退订回调。复用上层回调时，仅保留动态增减
  /// Focus 所需的键；整棵子树换父后也不改变已挂载的键所对应的 Widget 类型。
  Widget _widgetChild(Widget child) {
    if (child is Div) return child;
    final standalone = getElementForInheritedWidgetOfExactType<BuildLifetime>() == null;
    if (child.key is! GlobalKey) {
      final previous = _contentKey.currentWidget;
      if (previous is BuildLifetime || (standalone && previous == null)) {
        return _wrapFocusChild(BuildLifetime(key: _contentKey, child: child));
      }
      child = KeyedSubtree(key: _contentKey, child: child);
    }
    return _wrapFocusChild(standalone ? BuildLifetime(child: child) : child);
  }

  /// 焦点节点已挂在 DivElement 上，不能再次 attach。通过不参与遍历和语义的
  /// Flutter Focus 向后代提供挂点，让原生 FocusScope / ExcludeFocus 保持原有顺序。
  Widget _wrapFocusChild(Widget child) {
    final parent = _focus?.node ?? _parentFocus;
    if (parent == null) return child;
    final enabled = _focus == null || !disabled;
    return Focus(
      parentNode: parent,
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: enabled,
      descendantsAreTraversable: enabled,
      includeSemantics: false,
      child: child,
    );
  }

  Object? _syncChildListenable(Object? child) {
    final listenable = child is ValueListenable<Object?> ? child : null;
    if (!identical(_childListenable, listenable)) {
      _unsubscribeChildListenable();
      _childListenable = listenable;
      listenable?.addListener(_handleChildChanged);
    }
    return listenable == null ? child : listenable.value;
  }

  void _unsubscribeChildListenable() {
    _childListenable?.removeListener(_handleChildChanged);
    _childListenable = null;
  }

  void _updateContent(Object? child) {
    _childNeedsUpdate = false;
    _updatingContent = true;
    try {
      // 子类仍可把 null 转为内容；真正的空盒不必进子树替换和载荷清理流程。
      final next = resolveContent(child);
      if (next != null || renderObject.semantics != null || _child != null || renderObject.content != null) {
        _rebuildChildrenAndPayload(next);
      }
      // 已持焦的子树换父时主焦点没变，Flutter 不会另发焦点通知。
      _focus?.syncWithin();
    } finally {
      _updatingContent = false;
    }
  }

  void _rebuildChildrenAndPayload(Object? child) {
    if (child is Widget) assert(_debugAssertNoFlutterParentDataWidget(child));
    // 使用本轮已提交的声明，不再次触发 Button 等子类的派生 getter。
    final semantics = renderObject.semantics;
    // 只有声明兄弟阻断的视图需要独立外层宿主；普通语义继续沿用原结构。
    if (semantics != null && declaresSiblingBlocking(semantics)) {
      Widget? boundaryChild;
      var mergeScalarSemantics = false;
      if (child is Widget) {
        boundaryChild = child;
      } else if (child != null) {
        boundaryChild = _semanticsChild(child);
        if (boundaryChild == null) {
          mergeScalarSemantics = true;
          boundaryChild = Div(
            style: Style(textOptions: _style?.textOptions),
            child: child,
          );
          // 原先标量内容与显式名称共用节点；保留显式名称覆盖内容名称的行为。
          final properties = semantics.properties;
          if (properties.label != null || properties.attributedLabel != null) {
            boundaryChild = ExcludeSemantics(child: boundaryChild);
          }
        }
      }
      child = DivSemanticsFrame(host: renderObject, mergeScalarSemantics: mergeScalarSemantics, child: boundaryChild);
    } else if (semantics?.container == true && child != null) {
      final boundaryChild = child is Widget ? child : _semanticsChild(child);
      if (boundaryChild != null) child = DivSemanticsFrame(host: renderObject, child: boundaryChild);
    }
    final box = renderObject;
    final current = box.content;
    if (child == null || child is Widget) {
      if (current != null) {
        if (_child != null) _replaceChild(null);
        box.commitContent(null);
      }
      _replaceChild(child == null ? null : _widgetChild(child as Widget));
      return;
    }

    // 旧插槽先退出，再切换模块。保留同种文本的环境与内联元素。
    if (_child != null && (current == null || !DivContent.canUpdate(current, child))) _replaceChild(null);
    box.commitContent(child is Iterable ? TextSpan(children: DivContentAccess.inlineChildren(child)) : child);
    final content = box.content!;
    if (content is TextEngine) {
      final old = _child?.widget as _TextEnvironment?;
      if (old == null || old.isIcon != content.isIcon) _replaceChild(_TextEnvironment(content, this));
      (_child! as _TextEnvironmentElement)._updateSpans();
    } else if (content is IconEngine) {
      final data = content.payload;
      content.onFallbackChanged = data.placeholder == null && data.error == null ? null : markContentNeedsBuild;
      final fallback = content.fallback;
      if (fallback != null || _child != null) {
        _replaceChild(fallback == null ? null : _widgetChild(fallback));
      }
    }
  }

  /// 需要独立语义边界时，复合文本仍使用本节点的段落参数。
  Widget? _semanticsChild(Object value) => value is Iterable || value is InlineSpan
      ? Div(
          style: .new(textOptions: _style?.textOptions),
          child: value,
        )
      : null;

  static bool _debugAssertNoFlutterParentDataWidget(Object child) {
    if (child is! ParentDataWidget) return true;
    throw FlutterError(
      'Div.child 不接受 Flutter ParentDataWidget (${child.runtimeType})。\n'
      'Positioned 应直接放在配套的 Stack 中，Expanded、Flexible、Spacer 应直接放在 Flex 中；\n'
      'Div 只保留单 child 盒布局；多子布局请直接使用 Flutter 官方布局组件。',
    );
  }
}
