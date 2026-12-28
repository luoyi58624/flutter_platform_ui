part of 'element.dart';

/// Div 的组合入口。不对外导出：外部受控配置由 Widget 更新，交互来自真实输入。
@internal
extension DivElementBinding on DivElement {
  /// RenderObjectElement 已有祖先和环境、尚未创建盒子。先求目标，再一次性提供首帧。
  RenderDiv createBox() {
    final style = _style = widgetStyle;
    final plain = style == null || StyleVariants.isPlain(style);
    if (!plain) _stateBits = StyleVariants.readEnvironmentStates(this, style);
    if (widget.disabled) _set(.disabled, true);
    if (widget.selected) _set(.selected, true);
    final parent = StyleDependencyScope.maybeHostOf(this, inherit: true);
    if (parent != null) _linkParent(parent);
    final target = _evaluate();
    final frame = !plain && (style.starting != null || StyleVariants.mayDeclareAnimationsOf(style))
        ? _ensureTimeline(target).initial()
        : target;
    assert(BenchmarkProbe.trace(this, 'commit', FieldMask.empty));
    final box = _DivBox(this, frame, widget.semantics);
    _timeline?._scheduleMeasurement(box);
    if (style?.options?.physicalPixels == true) {
      box.syncDecorationPixelRatio(MediaQuery.maybeDevicePixelRatioOf(this));
    }
    return box;
  }

  _Timeline _ensureTimeline([ResolvedStyle? initial]) => _timeline ??= _Timeline(this, initial ?? currentStyle);

  /// Widget 更新和继承环境变化合用入口。只有改变了匹配路径或声明才重新求目标。
  void syncWidget() {
    BuildDependencyPhase.withOrigin(this, () {
      final style = widgetStyle;
      final environment = StyleVariants.readEnvironmentStates(this, style);
      if (style?.options?.physicalPixels == true) {
        renderObject.syncDecorationPixelRatio(MediaQuery.maybeDevicePixelRatioOf(this));
      }
      updateInputs(
        styleParent: StyleDependencyScope.maybeHostOf(this, inherit: true),
        style: style,
        event: widget.event,
        semantics: widget.semantics,
        disabled: widget.disabled,
        selected: widget.selected,
        environmentStates: environment,
        themeSwitch: ThemeModeProvider.switchingOf(this),
      );
    });
  }

  /// 一批配置只提交一次。先校验声明，再由旧回调结清输入；重入的新配置优先。
  void updateInputs({
    required DivElement? styleParent,
    required Style? style,
    required Event? event,
    required Semantics? semantics,
    required bool disabled,
    required bool selected,
    required int environmentStates,
    required ThemeModeData? themeSwitch,
  }) {
    _checkAlive();
    final interest = StyleVariants.variantStatesMaskOf(style);
    final revision = ++_revision;
    final outer = _pendingInputs == null;
    _pendingInputs ??= 0;
    try {
      final old = _stateBits;
      _set(.selected, selected);
      _stateBits = (_stateBits & ~StyleVariants.environmentMask) | environmentStates;
      _statesChanged(old);
      _changeDisabled(disabled);
      if (_disposed || revision != _revision) return;
      if (_linkParent(styleParent) || _remount) _requestInput();
      _replaceStyle(style, interest);
      if (_disposed || revision != _revision) return;
      renderObject.commitSemantics(semantics);
      _updateEvent(event);
      if (themeSwitch != null && !_disposed && revision == _revision && _pendingInputs == DivElement._resolveInput) {
        _ensureTimeline().markTheme(themeSwitch);
      }
    } finally {
      if (outer) _flushInputs();
    }
  }

  /// 同步更新选择等局部来源；不从输入回调里重新登记环境依赖。
  void refreshDeclaration() {
    final next = widgetStyle;
    final interest = StyleVariants.variantStatesMaskOf(next);
    final oldInterest = StyleVariants.variantStatesMaskOf(_style);
    if ((interest ^ oldInterest) & StyleVariants.environmentMask != 0 ||
        next?.options?.physicalPixels != _style?.options?.physicalPixels) {
      markNeedsBuild();
      return;
    }
    _replaceStyle(next, interest);
  }

  void _replaceStyle(Style? next, int interest) {
    if (identical(_style, next)) return;
    final previous = _style;
    _style = next;
    if (previous == next) return;
    _explicitMask = null;
    final outer = _pendingInputs == null;
    _pendingInputs = DivElement._resolveInput;
    try {
      _syncInterest(StyleVariants.variantStatesMaskOf(previous) ^ interest);
    } finally {
      if (outer) _flushInputs();
    }
  }

  /// 先稳定画面再发布状态。监听内多次写入只合并到下一轮，不递归派发。
  void _flushInputs() {
    try {
      while (_pendingInputs != 0 && !_disposed && !_deactivated) {
        final resolve = _pendingInputs == DivElement._resolveInput;
        _pendingInputs = 0;
        if (resolve) {
          final mounting = _remount;
          _remount = false;
          _resolve(mounting: mounting);
        }
        if (_disposed || _pendingInputs != 0) continue;
        _stateSource?.updateNodeStateBits(_stateBits);
        if (_pendingInputs == 0 && !_disposed) _styleChanges?.value = currentStyle;
      }
    } finally {
      _pendingInputs = null;
    }
  }

  void _requestInput({bool resolve = true}) {
    final outer = _pendingInputs == null;
    if (_pendingInputs != DivElement._resolveInput) {
      _pendingInputs = resolve ? DivElement._resolveInput : DivElement._notifyInput;
    }
    if (outer) _flushInputs();
  }

  /// 独立引擎与普通 Div 共用同一个声明求值入口。父级只提供当前帧。
  ResolvedStyle _evaluate({ResolvedStyle? previous, FieldMask theme = FieldMask.empty}) {
    assert(BenchmarkProbe.trace(this, 'resolve', theme));
    return StyleEngin.evaluate(
      style: _style,
      parent: _styleParent?.currentStyle,
      state: _stateBits,
      previousVars: previous?.vars,
    );
  }

  /// 输入变化才重新解析；动画采样直接进入 [_commit]。
  void _resolve({bool mounting = false, FieldMask theme = FieldMask.empty, bool inherited = false}) {
    final target = _evaluate(previous: currentStyle, theme: theme);
    if (_timeline == null &&
        !StyleVariants.mayDeclareTransitionsOf(_style) &&
        !StyleVariants.mayDeclareAnimationsOf(_style)) {
      _commit(target, theme: theme, inherited: inherited);
    } else {
      _ensureTimeline().resolve(target, mounting: mounting, theme: theme, inherited: inherited);
    }
  }

  /// 共享帧间差异：由渲染对象处理本地失效，Element 只处理订阅和可继承部分。
  void _commit(
    ResolvedStyle value, {
    FieldMask? changes,
    FieldMask theme = FieldMask.empty,
    bool inherited = false,
    bool instantTheme = false,
  }) {
    final previous = currentStyle;
    final fields = changes ?? FieldSpecs.diff(previous, value);
    if (instantTheme) theme = fields;
    assert(BenchmarkProbe.trace(this, 'commit', theme));
    if (identical(previous, value)) return;
    renderObject.commitFrame(value, fields);
    if (_disposed || !identical(value, currentStyle)) return;
    if (_textStyleBuildDeps != null &&
        (!identical(previous.textStyle, value.textStyle) ||
            previous.textOptions != value.textOptions ||
            previous.textDecorationLine != value.textDecorationLine ||
            previous.textBackgroundColor != value.textBackgroundColor)) {
      _textStyleBuildDeps!.notifyCommit({flutter.TextStyle: value.effectiveTextStyle()});
    }
    final selection =
        previous.selectionBackgroundColor != value.selectionBackgroundColor ||
        previous.selectionColor != value.selectionColor;
    if (selection) {
      _selectionBuildDeps?.notifyCommit({OnSelectionPaint: (value.selectionBackgroundColor, value.selectionColor)});
      _visitStyleChildren((child) => child._repaintSelection());
    }
    // evaluate 已把等值表稳定为上一帧引用；纯变量传播在 _inherit 中做相同判定。
    // 动画采样只写字段，保留变量表。这里不能反向再扫描一次宽表。
    final vars = !identical(previous.vars, value.vars);
    if (vars) {
      assert(++BenchmarkProbe.varHostChanges > 0);
      assert(_varsBuildDeps == null || BenchmarkProbe.trace(this, 'vars', theme));
      _varsBuildDeps?.notifyCommit(value.vars);
    }
    if (_styleChildren != null && (fields.isNotEmpty || vars)) {
      final pass = fields.isEmpty ? FieldMask.empty : FieldMask.and(fields, inheritedFieldsMask);
      if (pass.isNotEmpty || vars) {
        assert(inherited || ++BenchmarkProbe.propagateCount > 0);
        assert(!vars || ++BenchmarkProbe.varChildWalks > 0);
        final animation = theme.isEmpty ? FieldMask.empty : FieldMask.and(theme, pass);
        _visitStyleChildren((child) => child._inherit(pass, animation, vars));
      }
    }
    if (!_disposed && _pendingInputs == null) _styleChanges?.value = currentStyle;
  }

  void _disposeStyle() {
    _unlinkParent();
    _visitStyleChildren((child) {
      child._styleParent = null;
      child._requestInput();
    });
    _styleChildren = null;
    _input?.onTapChanged = null;
    _input?.dispose();
    _input = null;
    _timeline?.dispose();
    _timeline = null;
    _stateSource?.dispose();
    _stateSource = null;
    _varsBuildDeps?.dispose();
    _varsBuildDeps = null;
    _textStyleBuildDeps?.dispose();
    _textStyleBuildDeps = null;
    _selectionBuildDeps?.dispose();
    _selectionBuildDeps = null;
    _styleChanges?.dispose();
    _styleChanges = null;
    _style = null;
  }
}
