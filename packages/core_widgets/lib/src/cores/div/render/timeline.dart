part of 'div.dart';

/// 只有声明输入经过这条时间线：算目标、叠加关键帧和过渡，再提交当前帧。
/// RenderDiv.resolved 的调用方直接提供当前帧，不需要时钟，也不走这里。
extension _StyleFrames on RenderDiv {
  /// 首挂和输入变化时各求一次目标。挂载不为普通字段启动过渡。
  InheritedDelta? _reresolve({
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
    bool inWalk = false,
    bool mounting = false,
  }) {
    if (_isDisposing) return null;
    // 零时长主题切换不新建动画驱动，已有驱动仍参与本轮级联以处理在途动画。
    final theme = _pendingThemeTransition;
    final needsDriver =
        !mounting &&
        (_hasActiveAnimations ||
            (theme == null ? StyleVariants.mayDeclareTransitionsOf(_style) : theme.duration != Duration.zero));
    final previous = _committedResolved;
    assert(BenchmarkProbe.trace(this, 'resolve', inheritedThemeAnimationMask));
    final target = StyleEngin.evaluate(
      style: _style,
      parent: _parentResolved,
      state: _stateBits,
      previousVars: previous.inheritedVars,
    );
    _targetResolved = target;
    final keyframes = _syncKeyframes(target);
    final frame = keyframes == null
        ? target
        : CascadeTick.writeFieldsFromAnimation(oldCommitted: target, fieldValues: keyframes).$1;
    final sample = needsDriver
        ? CascadeTick.tick(
            newTarget: frame,
            oldCommitted: previous,
            style: _style,
            state: _stateBits,
            driver: _animDriver,
            createDriver: _animDriver == null ? _ensureAnimDriver : null,
            forceTransitionDuration: theme?.duration,
            forceTransitionCurve: theme?.curve,
            inheritedThemeAnimationMask: inheritedThemeAnimationMask,
            keyframeAnimationMask: keyframes == null ? .empty : FieldSpecs.maskOf(keyframes.keys),
          )
        : null;
    // 瞬时切换没有后续动画帧，直接把本帧变化作为主题终值传下去，避免子节点再启动自己的过渡。
    return _commitResolved(
      sample?.newCommitted ?? frame,
      sample?.changedMask,
      checkedVars: previous.inheritedVars,
      inWalk: inWalk,
      instantTheme: theme?.duration == Duration.zero,
      themeAnimationMask: inheritedThemeAnimationMask,
    );
  }

  void _onAnimTick() {
    if (_isDisposing || !attached) return;
    final driver = _animDriver!;
    final fieldValues = <TransitionField, Object?>{};
    var themeAnimationMask = FieldMask.empty;
    for (final field in driver.activeFields) {
      final anim = driver.animationOf(field);
      if (anim == null) continue;
      fieldValues[field] = anim.currentValue();
      if (anim.isThemeMode) {
        themeAnimationMask = FieldMask.setBit(themeAnimationMask, field.index);
      }
    }
    if (fieldValues.isNotEmpty) _commitSample(fieldValues, themeAnimationMask);
  }

  /// 过渡、关键帧和入场都从当前帧只写入变化字段，不重新解析声明。
  void _commitSample(Map<TransitionField, Object?> values, [FieldMask theme = FieldMask.empty]) {
    final (next, changes) = CascadeTick.writeFieldsFromAnimation(oldCommitted: _committedResolved, fieldValues: values);
    if (changes.isNotEmpty) _commitResolved(next, changes, themeAnimationMask: theme);
  }

  // 同帧 Widget 重建也使用主题过渡，帧末清理。
  void _markThemeTransition(ThemeModeData value) {
    if (!_styleAttached) return;
    _pendingThemeTransition = value;
    if (_pendingThemeClearScheduled) return;
    _pendingThemeClearScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pendingThemeClearScheduled = false;
      _pendingThemeTransition = null;
    });
  }

  TickerModeData get _effectiveTickerMode => _tickerModeActive
      ? (_tickerModeNotifier?.value ?? TickerModeData.fallback)
      : const TickerModeData(enabled: false, forceFrames: false);

  /// 两条时间线共用一份订阅。时钟开始前取得当前模式，最后一个停表后立即解绑。
  void _syncTickerSource() {
    final running = (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false);
    final source = _tickerModeActive && attached && running ? _host?.tickerModeNotifier : null;
    if (!identical(source, _tickerModeNotifier)) {
      _tickerModeNotifier?.removeListener(_updateTickerMode);
      _tickerModeNotifier = source;
      source?.addListener(_updateTickerMode);
    }
    _updateTickerMode();
  }

  /// 第一个有效过渡才创建驱动。
  StyleAnimationDriver _ensureAnimDriver() {
    final existing = _animDriver;
    if (existing != null) return existing;
    assert(++BenchmarkProbe.animDriverInstantiateCount > 0);
    return _animDriver = StyleAnimationDriver(
      onTick: _onAnimTick,
      lengthSnapshotResolver: _resolveLengthSnapshot,
      onActivity: _syncTickerSource,
    );
  }

  /// 读取时不创建驱动。
  bool get _hasActiveAnimations => _animDriver?.hasActiveAnimations ?? false;

  /// 在提交前取得当前帧或被摘除字段的恢复值。延迟期没有填充时使用基础样式。
  Map<TransitionField, Object?>? _syncKeyframes(ResolvedStyle target) {
    var runner = _keyframeRunner;
    if (runner == null && !StyleVariants.mayDeclareAnimationsOf(_style)) return null;
    final anims = CascadeTick.effectiveAnimations(style: _style, state: _stateBits);
    if (runner == null) {
      if (anims.isEmpty || anims.every((animation) => animation.keyframes.isEmpty)) return null;
      runner = _keyframeRunner = KeyframeRunner(onTick: _onKeyframeTick, onActivity: _syncTickerSource);
    }
    runner.sync(anims);
    final values = runner.sample(target);
    if (!runner.hasClocks) {
      runner.dispose();
      _keyframeRunner = null;
    }
    return values.isEmpty ? null : values;
  }

  /// 时间推进只采样，不重新解析声明。
  void _onKeyframeTick() {
    final runner = _keyframeRunner;
    if (runner == null || _isDisposing || !attached) return;
    final values = runner.sample(_targetResolved);
    if (values.isEmpty) return;
    if (_hasActiveAnimations) {
      for (final field in values.keys) {
        _animDriver!.cancelAnimation(field);
      }
    }
    _commitSample(values);
  }

  /// `Style.starting`（CSS `@starting-style` 等价）：首次挂载帧以
  /// starting 声明值为起点、向 committed 基值启动 transition。
  ///
  /// 规则见 [Style.starting] 文档：仅 effective transitions 覆盖的非离散
  /// 字段生效；保留节点重挂不重播。
  void _maybeStartEnterTransitions() {
    final starting = _style?.starting;
    if (starting == null) return;
    final startingValues = StyleSpec.of(starting).declarations;
    if (startingValues.isEmpty) return;

    final state = _stateBits;
    Map<TransitionField, Object?>? pinValues;
    for (final (field, startValue) in startingValues) {
      if (field.isDiscrete || (_keyframeRunner?.applies(field) ?? false)) continue;
      final transition = CascadeTick.firstCoveringTransition(style: _style, state: state, field: field);
      if (transition == null || (transition.duration == Duration.zero && transition.delay == Duration.zero)) {
        continue;
      }
      final targetValue = field.read(_committedResolved);
      if (startValue == targetValue) continue;
      final animation = FieldAnimation(
        field: field,
        from: startValue,
        to: targetValue,
        duration: transition.duration,
        curve: transition.curve,
        delay: transition.delay,
      );
      _ensureAnimDriver().startAnimation(animation);
      (pinValues ??= <TransitionField, Object?>{})[field] = startValue;
    }
    // 首帧使用起始值；后续过渡按时钟采样。
    if (pinValues != null) _commitSample(pinValues);
  }

  /// 将 width / height 的 auto 端点冻结为真实 used-size，供 transition 连续插值。
  double? _resolveLengthSnapshot(TransitionField field, bool fromAuto) {
    if (!attached) return null;
    if (fromAuto) {
      if (!hasSize) return null;
      return field == .width ? _boxSize.width : _boxSize.height;
    }
    // explicit → auto 的终点依赖更新后的 child、目标样式与父约束。style setter
    // 发生在 child update 之前，此处只登记；同帧真实 layout 会一次性测出终点。
    _pendingAutoLengthSnapshotMask = FieldMask.setBit(_pendingAutoLengthSnapshotMask, field.index);
    markNeedsLayout();
    return null;
  }

  /// 在真实 layout 中用最终 target 样式和已更新 child 补齐 `to:auto` 快照。
  void _resolvePendingAutoLengthSnapshots(_BoxLayout committed) {
    final pending = _pendingAutoLengthSnapshotMask;
    if (pending.isEmpty) return;
    _pendingAutoLengthSnapshotMask = FieldMask.empty;

    final driver = _animDriver;
    if (driver == null) return;
    final widthAnimation = FieldMask.has(pending, TransitionField.width.index) ? driver.animationOf(.width) : null;
    final heightAnimation = FieldMask.has(pending, TransitionField.height.index) ? driver.animationOf(.height) : null;
    final needsWidth = widthAnimation != null && widthAnimation.to == null && _targetResolved.box.width == null;
    final needsHeight = heightAnimation != null && heightAnimation.to == null && _targetResolved.box.height == null;
    if (!needsWidth && !needsHeight) return;

    // 两轴同时 auto 只做一次真实子树测量；随后正式 layout 会按动画当前值再排
    // 一次，故目标测量产生的 child offset/size 不会泄漏到本帧输出。
    final autoSize = _layoutBoxSizeForResolved(_targetResolved, committed);
    // 子树布局可同步更换目标或销毁节点。只允许将结果写回开始测量的那一代。
    if (_isDisposing || !attached) return;
    if (needsWidth && identical(driver.animationOf(.width), widthAnimation)) {
      widthAnimation.replaceNullLerpEndpoint(.pixels(autoSize.width));
    }
    if (needsHeight && identical(driver.animationOf(.height), heightAnimation)) {
      heightAnimation.replaceNullLerpEndpoint(.pixels(autoSize.height));
    }
  }
}
