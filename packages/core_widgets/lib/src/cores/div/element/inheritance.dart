part of 'element.dart';

/// 继承只认最近的逻辑 Div。真实树中的 Padding、Overlay 和手工盒子无需参与。
@internal
extension DivInheritance on DivElement {
  /// 叶子不存集合；普通单子链没有 Set 分配，出现分支才升级。
  bool _linkParent(DivElement? next) {
    if (identical(next, _styleParent)) return false;
    if (identical(next, this)) throw StateError('不能把自己作为样式父级。');
    next?._checkAlive();
    // 捕获主题可能把已有子树挂回自己的后代；普通首挂没有后代，绝不扫描祖先。
    if (_styleChildren != null) {
      for (var ancestor = next?._styleParent; ancestor != null; ancestor = ancestor._styleParent) {
        if (identical(ancestor, this)) throw StateError('样式父级不能是自身的后代。');
      }
    }
    _unlinkParent();
    _styleParent = next;
    if (next != null) {
      final children = next._styleChildren;
      if (children == null) {
        next._styleChildren = this;
      } else if (children is DivElement) {
        next._styleChildren = <DivElement>{children, this};
      } else {
        (children as Set<DivElement>).add(this);
      }
    }
    return true;
  }

  void _unlinkParent() {
    final parent = _styleParent;
    if (parent == null) return;
    _styleParent = null;
    final children = parent._styleChildren;
    if (identical(children, this)) {
      parent._styleChildren = null;
    } else if (children is Set<DivElement>) {
      children.remove(this);
      if (children.length == 1) parent._styleChildren = children.single;
    }
  }

  /// 后代提交可以同步换父，迭代快照不能让已经失效的边继续传播。
  void _visitStyleChildren(void Function(DivElement child) visit) {
    final children = _styleChildren;
    if (children is DivElement) {
      if (!children._remount) visit(children);
    } else if (children is Set<DivElement>) {
      for (final child in children.toList(growable: false)) {
        if (identical(child._styleParent, this) && !child._remount) visit(child);
      }
    }
  }

  /// 遮挡只剪掉计算。下次解除遮挡直接读取父节点最新帧，不缓存旧父快照。
  void _inherit(FieldMask incoming, FieldMask theme, bool vars) {
    if (_deactivated || _disposed) return;
    assert(!vars || ++BenchmarkProbe.varHostVisits > 0);
    final fields = incoming.isEmpty
        ? FieldMask.empty
        : FieldMask.andNot(incoming, _explicitMask ??= StyleSpec.explicitInheritedMask(_style));
    if (fields.isNotEmpty || (vars && StyleVariants.hasVariantVarsOf(_style))) {
      if (theme.isNotEmpty) {
        theme = .andNot(.and(theme, fields), StyleSpec.activeVariantDeclaredMask(_style, _stateBits));
      }
      _resolve(theme: theme, inherited: true);
      return;
    }
    if (!vars) return;
    // 纯变量变化不重算普通声明，不重启动画，更不需要重新布局。
    final parent = _styleParent;
    final base = parent == null ? InheritedVars.empty : InheritedVars.of(parent.currentStyle.vars);
    final nextVars = base.merge(_style?.vars);
    final current = currentStyle;
    if (identical(nextVars, current.vars) || nextVars == current.vars) return;
    final next = current.copyWith(vars: nextVars);
    final timeline = _timeline;
    if (timeline != null) {
      timeline.target = identical(timeline.target, current) ? next : timeline.target.copyWith(vars: nextVars);
      // 换了目标快照，尚未完成的 auto 测量也要由新一代接收。已启动的时钟不重置。
      timeline._scheduleMeasurement(renderObject);
    }
    _commit(next, changes: .empty, inherited: true);
  }

  void _repaintSelection() {
    final participant = selectionParticipantOf(renderObject);
    if (participant?.currentSelectionRange != null) participant!.markNeedsPaint();
    _visitStyleChildren((child) => child._repaintSelection());
  }

  /// 只登记基于已提交正文样式的构建依赖。
  flutter.TextStyle readTextStyleForBuild(Element reader) {
    final text = currentStyle.effectiveTextStyle();
    final dependencies = _textStyleBuildDeps ??= VarsBuildDependents({flutter.TextStyle: text});
    dependencies.register(reader, flutter.TextStyle);
    return text;
  }

  /// 两个选区颜色可以来自不同祖先，分别向真正读取的节点登记。
  OnSelectionPaint resolveSelectionPaint({Element? reader}) {
    Color? background, foreground;
    for (DivElement? source = this; source != null; source = source._styleParent) {
      final value = source.currentStyle;
      if (reader != null) {
        final dependencies = source._selectionBuildDeps ??= VarsBuildDependents({
          OnSelectionPaint: (value.selectionBackgroundColor, value.selectionColor),
        });
        dependencies.register(reader, OnSelectionPaint);
      }
      background ??= value.selectionBackgroundColor;
      foreground ??= value.selectionColor;
      if (background != null && foreground != null) break;
    }
    return background == null && foreground == null ? .empty : .new(bgColor: background, color: foreground);
  }

  /// 编辑器只需知道最终命中的过渡，不需要访问状态位。
  Transition? transitionFor(TransitionField field) =>
      CascadeTick.firstCoveringTransition(style: _style, state: _stateBits, field: field);

  /// 未定义的变量也登记，确保首次赋值后读者会刷新。
  Object? readVariableForBuild(Element reader, Object key, InheritedElement scope) {
    final vars = currentStyle.vars;
    assert(_varsBuildDeps != null || ++BenchmarkProbe.varSources > 0);
    final dependencies = _varsBuildDeps ??= VarsBuildDependents(vars);
    dependencies.register(reader, key, scope);
    return vars[key];
  }
}
