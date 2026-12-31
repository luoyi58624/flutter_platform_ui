part of 'element.dart';

/// 只连接 Element 树中最近的 Div。普通 Widget 不持有或转发样式。
@internal
extension DivInheritance on DivElement {
  /// Div 在挂载期间已记住父级；普通读者按当前树位置查找，兼容 Div 的派生组件。
  static DivElement? nearest(BuildContext context) =>
      context is DivElement ? context._styleParent : _findAncestor(context);

  static DivElement? _findAncestor(BuildContext context) {
    DivElement? result;
    context.visitAncestorElements((ancestor) {
      if (ancestor is! DivElement) return true;
      result = ancestor;
      return false;
    });
    return result;
  }

  /// 仅当本节点也以读者身份调用 Div.of 时才需要，与级联关系无关。
  void trackSource(BuildDependencySource source) => (_subscriptions ??= {}).add(source);

  /// 叶子不存集合；普通单子链没有 Set 分配，出现分支才升级。
  void _linkParent(DivElement? next) {
    assert(_styleParent == null);
    if (next == null) return;
    _styleParent = next;
    final children = next._styleChildren;
    if (children == null) {
      next._styleChildren = this;
    } else if (children is DivElement) {
      next._styleChildren = <DivElement>{children, this};
    } else {
      (children as Set<DivElement>).add(this);
    }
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
    final current = currentStyle;
    final base = _styleParent?.currentStyle.themeVars ?? ThemeVars.empty;
    final nextVars = base.select(_varsDark).merge(_style?.vars).stabilize(current.themeVars);
    if (identical(nextVars, current.themeVars)) return;
    final next = current.copyWith(vars: nextVars);
    _timeline?.inheritVars(current, next);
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
  TransitionStyle? transitionFor(TransitionField field) =>
      CascadeTick.firstCoveringTransition(style: _style, state: _stateBits, field: field);

  /// 未定义的变量也登记，确保首次赋值后读者会刷新。
  Object? readVariableForBuild(Element reader, Object key, {Brightness? brightness, bool reverse = false}) {
    final vars = currentStyle.themeVars;
    assert(_varsBuildDeps != null || ++BenchmarkProbe.varSources > 0);
    final dependencies = _varsBuildDeps ??= VarsBuildDependents(vars);
    // 普通 Widget 可以直接在 Div 下插入局部主题，中间没有新的 Div 来选表。
    if (brightness == null && ThemeModeProvider.crossesScope(reader, this)) {
      brightness = ThemeModeProvider.isDark(reader) != reverse ? .dark : .light;
      reverse = false;
    }
    return dependencies.readVariable(reader, key, brightness, reverse);
  }
}
