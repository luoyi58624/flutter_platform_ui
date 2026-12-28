part of 'element.dart';

/// 每个实际使用动画的节点才有一份时间线。两种动画共用时钟环境，
/// 采样只写入发生变化的字段，不重新构建 Widget，也不重复解析 Style。
final class _Timeline {
  _Timeline(this._node, this.target);

  final DivElement _node;
  ResolvedStyle target;
  StyleAnimationDriver? _animDriver;
  KeyframeRunner? _keyframeRunner;
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  ThemeModeData? _pendingThemeTransition;
  bool _pendingThemeClearScheduled = false;
  FieldMask _pendingAuto = .empty;

  Style? get _style => _node._style;
  int get _stateBits => _node._stateBits;

  /// 关键帧的首个取样发生在建盒之前。普通过渡不参与首挂。
  ResolvedStyle initial() {
    final values = _syncKeyframes(target);
    return values == null ? target : CascadeTick.writeFieldsFromAnimation(oldCommitted: target, fieldValues: values).$1;
  }

  /// 先叠加关键帧，再由未被占用的字段参与过渡。
  void resolve(ResolvedStyle next, {required bool mounting, required FieldMask theme, required bool inherited}) {
    target = next;
    final previous = _node.currentStyle;
    final parameters = _pendingThemeTransition;
    final needsDriver =
        !mounting &&
        (_hasActiveAnimations ||
            (parameters == null
                ? StyleVariants.mayDeclareTransitionsOf(_style)
                : parameters.duration != Duration.zero));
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
            forceTransitionDuration: parameters?.duration,
            forceTransitionCurve: parameters?.curve,
            inheritedThemeAnimationMask: theme,
            keyframeAnimationMask: keyframes == null ? .empty : FieldSpecs.maskOf(keyframes.keys),
          )
        : null;
    _scheduleMeasurement();
    _node._commit(
      sample?.newCommitted ?? frame,
      changes: sample?.changedMask,
      inherited: inherited,
      instantTheme: parameters?.duration == Duration.zero,
      theme: theme,
    );
  }

  void _onAnimTick() {
    if (!_node._isActiveInTree || !_node.renderObject.attached) return;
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
    final (next, changes) = CascadeTick.writeFieldsFromAnimation(oldCommitted: _node.currentStyle, fieldValues: values);
    if (changes.isNotEmpty) _node._commit(next, changes: changes, theme: theme);
  }

  // 同帧 Widget 重建也使用主题过渡，帧末清理。
  void markTheme(ThemeModeData value) {
    _pendingThemeTransition = value;
    if (_pendingThemeClearScheduled) return;
    _pendingThemeClearScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pendingThemeClearScheduled = false;
      _pendingThemeTransition = null;
    });
  }

  void _updateTickerMode() {
    final value = _tickerModeNotifier?.value ?? TickerModeData.fallback;
    _animDriver?.tickerMode = value;
    _keyframeRunner?.tickerMode = value;
  }

  /// 两条时间线共用一份订阅。时钟开始前取得当前模式，最后一个停表后立即解绑。
  void _syncTickerSource() {
    final running = (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false);
    final source = running && _node._isActiveInTree ? TickerMode.getValuesNotifier(_node) : null;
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
    if (runner == null || !_node._isActiveInTree || !_node.renderObject.attached) return;
    final values = runner.sample(target);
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
  void startEntrance() {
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
      final targetValue = field.read(_node.currentStyle);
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

    _scheduleMeasurement();
    if (pinValues != null) _commitSample(pinValues);
  }

  /// 离开 auto 时读取上次真实盒尺寸，进入 auto 必须等新内容参与布局。
  double? _resolveLengthSnapshot(TransitionField field, bool fromAuto) {
    final box = _node.renderObject;
    if (!box.attached) return null;
    if (fromAuto) {
      if (!box.hasSize) return null;
      return field == .width ? box.boxSize.width : box.boxSize.height;
    }
    _pendingAuto = .setBit(_pendingAuto, field.index);
    return null;
  }

  /// 同一轮的两轴共用真实布局。期间换向或销毁时，旧结果不能写入新动画。
  void _scheduleMeasurement() {
    final fields = _pendingAuto;
    if (fields.isEmpty) return;
    final driver = _animDriver!;
    final width = FieldMask.has(fields, TransitionField.width.index) ? driver.animationOf(.width) : null;
    final height = FieldMask.has(fields, TransitionField.height.index) ? driver.animationOf(.height) : null;
    final w = width != null && width.to == null && target.box.width == null;
    final h = height != null && height.to == null && target.box.height == null;
    if (!w && !h) {
      _pendingAuto = .empty;
      _node.renderObject.cancelMeasurement();
      return;
    }
    final expected = target;
    _node.renderObject.measureOnLayout(expected, (size) {
      if (!_node._isActiveInTree || !identical(target, expected)) return;
      _pendingAuto = .empty;
      if (w && identical(width, driver.animationOf(.width))) {
        width.replaceNullLerpEndpoint(.pixels(size.width));
      }
      if (h && identical(height, driver.animationOf(.height))) {
        height.replaceNullLerpEndpoint(.pixels(size.height));
      }
    });
  }

  void stop() {
    _pendingAuto = .empty;
    _pendingThemeTransition = null;
    _animDriver?.cancelAll();
    _keyframeRunner?.reset();
    _tickerModeNotifier?.removeListener(_updateTickerMode);
    _tickerModeNotifier = null;
  }

  void dispose() {
    _tickerModeNotifier?.removeListener(_updateTickerMode);
    _tickerModeNotifier = null;
    _animDriver?.dispose();
    _keyframeRunner?.dispose();
  }
}
