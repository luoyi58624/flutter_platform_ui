part of 'element.dart';

/// 只供 Transition 操作自己的根节点。普通 Div 无需创建时间线或逐帧订阅。
@internal
extension DivMotionBinding on DivElement {
  /// 倒放时沿用原声明和时钟；显式切换进退场样式时才重启关键帧。
  void beginMotionPhase(Style? next, {bool? reverse}) {
    final timeline = _timeline;
    if (timeline == null) return;
    timeline._onIdle = null;
    final runner = timeline._keyframeRunner;
    timeline._backwards = reverse == true;
    if (reverse != null) {
      runner?.backwards = reverse;
      // 倒放不需要换 Style，主动按新方向求一次目标。
      timeline._changingDirection = true;
      _requestInput();
      return;
    }
    if (runner == null || !StyleVariants.mayDeclareAnimationsOf(next)) return;
    runner.reset();
    // 相同的声明会跳过常规样式更新，此时也要启动新一轮关键帧。
    if (_style == next) _requestInput();
  }

  /// 两路时钟都停止时唤醒一次。返回 false 表示本帧已经没有需要等待的动画。
  bool waitForMotion(VoidCallback onIdle) {
    final timeline = _timeline;
    if (timeline == null || !timeline._running) return false;
    timeline._onIdle = onIdle;
    return true;
  }
}

/// 每个实际使用动画的节点才有一份时间线。两种动画共用时钟环境，
/// 采样只写入发生变化的字段，不重新构建 Widget，也不重复解析 Style。
final class _Timeline {
  _Timeline(this._node, this.target);

  final DivElement _node;
  ResolvedStyle target;
  StyleAnimationDriver? _animDriver;
  KeyframeRunner? _keyframeRunner;
  bool _backwards = false;
  bool _changingDirection = false;
  VoidCallback? _onIdle;
  bool get _running => (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false);
  ValueListenable<TickerModeData>? _tickerModeNotifier;
  ThemeModeData? _pendingThemeTransition;
  bool _pendingThemeClearScheduled = false;

  // 只保护这次触摸释放时正在进入的字段。真实状态与目标照常变更，不把整份 Style 锁在按下态。
  static const _minPressProgress = .7;
  Map<TransitionField, Object?>? _press;
  late FieldMask _pressTracks;
  FieldMask _painted = FieldMask.empty;

  Style? get _style => _node._style;
  int get _stateBits => _node._stateBits;

  /// 首帧和倒放终点使用相同的归一化规则，忽略离散、未过渡和被关键帧覆盖的字段。
  (ResolvedStyle, Map<TransitionField, TransitionStyle>?) _startingFrame(Map<TransitionField, Object?>? values) {
    Map<TransitionField, TransitionStyle>? transitions;
    final starting = _style?.starting;
    if (starting != null) {
      for (final (field, value) in StyleSpec.of(starting).declarations) {
        if (field.isDiscrete || (_keyframeRunner?.applies(field) ?? false)) continue;
        final transition = CascadeTick.firstCoveringTransition(style: _style, state: _stateBits, field: field);
        if (transition == null || (transition.duration == .zero && transition.delay == .zero)) continue;
        (values ??= {})[field] = value;
        if (!_backwards) (transitions ??= {})[field] = transition;
      }
    }
    final frame = values == null
        ? target
        : CascadeTick.writeFieldsFromAnimation(oldCommitted: target, fieldValues: values).$1;
    return (frame, transitions);
  }

  /// 先按字段规则归一化，再让驱动使用真实端点；不会先提交目标又回写起点。
  ResolvedStyle initial() {
    final (frame, transitions) = _startingFrame(_syncKeyframes(target));
    if (transitions != null) {
      for (final MapEntry(key: field, value: transition) in transitions.entries) {
        final from = field.read(frame), to = field.read(target);
        if (from == to) continue;
        _ensureAnimDriver().startAnimation(
          .new(
            field: field,
            from: from,
            to: to,
            duration: transition.duration,
            curve: transition.curve,
            delay: transition.delay,
          ),
        );
      }
    }
    _releaseIfIdle();
    return frame;
  }

  /// 纯变量变化不重启时钟。不能用动画中间值覆盖终点；待测的 auto 也要跟随新目标。
  void inheritVars(ResolvedStyle previous, ResolvedStyle frame) {
    target = identical(target, previous) ? frame : target.copyWith(vars: frame.themeVars);
    _scheduleMeasurement(_node.renderObject);
  }

  /// 只有本次按下产生了进入轨道才跟踪，离散字段随同行的过渡保留，不替代动画时钟。
  void _trackPress(ResolvedStyle before) {
    _endPress();
    if (!_hasActiveAnimations) return;
    final changed = FieldSpecs.diff(before, target);
    _pressTracks = .and(changed, FieldSpecs.maskOf(_animDriver!.activeFields));
    if (_pressTracks.isNotEmpty) {
      _press = {for (final f in changed.fields) f: f.read(target)};
    }
  }

  void _endPress() {
    _press = null;
    _painted = .empty;
    EventInput.finishPress(_node._input);
  }

  /// 只保留仍能推进的进入目标。阶跃或量化值可能早于进度到达端点，不能等待已消失的轨道。
  ResolvedStyle _pressFrame(ResolvedStyle previous, ResolvedStyle frame, Map<TransitionField, Object?>? keyframes) {
    final held = _press!;
    var running = false;
    if (EventInput.isFinishingPress(_node._input) && _pendingThemeTransition == null) {
      held.removeWhere((field, value) {
        final old = field.read(previous), next = field.read(frame);
        if (next == value || old != value && old != next || keyframes?.containsKey(field) == true) return true;
        if (!FieldMask.has(_painted, field.index)) {
          final anim = _animDriver?.animationOf(field);
          if (anim == null) return FieldMask.has(_pressTracks, field.index);
          if (anim.isThemeMode || anim.to != value) return true;
          if (field.read(_node.currentStyle) == value || anim.progress >= _minPressProgress) return true;
        }
        running = true;
        return false;
      });
    }
    if (running) return CascadeTick.writeFieldsFromAnimation(oldCommitted: frame, fieldValues: held).$1;
    _endPress();
    return frame;
  }

  /// 先叠加关键帧，再由未被占用的字段参与过渡。
  void resolve(ResolvedStyle next, {required bool mounting, required FieldMask theme, required bool inherited}) {
    // 保留倒放目标，但只在换向那次求值镜像时间，不影响后续普通样式更新。
    final reverse = _changingDirection ? _backwards : null;
    _changingDirection = false;
    final previousTarget = target;
    target = next;
    final box = _node.renderObject;
    final previous = _node.currentStyle;
    final parameters = _pendingThemeTransition;
    final needsDriver =
        !mounting &&
        (_hasActiveAnimations ||
            (parameters == null
                ? StyleVariants.mayDeclareTransitionsOf(_style)
                : parameters.duration != Duration.zero));
    final keyframes = _syncKeyframes(target);
    if (_backwards) target = _startingFrame(null).$1;
    var frame = keyframes == null
        ? target
        : CascadeTick.writeFieldsFromAnimation(oldCommitted: target, fieldValues: keyframes).$1;
    if (_press != null && !_node.pressed) frame = _pressFrame(previousTarget, frame, keyframes);
    final sample = needsDriver
        ? CascadeTick.tick(
            newTarget: frame,
            oldCommitted: previous,
            previousBox: box.hasSize ? box.boxSize : null,
            style: _style,
            state: _stateBits,
            reverse: reverse,
            driver: _animDriver,
            createDriver: _animDriver == null ? _ensureAnimDriver : null,
            forceTransitionDuration: parameters?.duration,
            forceTransitionCurve: parameters?.curve,
            inheritedThemeAnimationMask: theme,
            keyframeAnimationMask: keyframes == null ? .empty : FieldSpecs.maskOf(keyframes.keys),
          )
        : null;
    _scheduleMeasurement(box);
    _node._commit(
      sample?.newCommitted ?? frame,
      changes: sample?.changedMask,
      inherited: inherited,
      instantTheme: parameters?.duration == Duration.zero,
      theme: theme,
    );
    _releaseIfIdle();
  }

  /// 空轨道、未命中变体和撤掉动效的节点不保留目标副本或时钟。
  /// 仍声明过渡时复用实际启动过的驱动；关键帧填充期即使停表也要保留采样。
  void _releaseIfIdle() {
    if (!identical(_node._timeline, this) || _press?.isNotEmpty == true) return;
    if (_keyframeRunner != null || _pendingThemeTransition != null) return;
    if (_animDriver != null && (_hasActiveAnimations || StyleVariants.mayDeclareTransitionsOf(_style))) return;
    _node._timeline = null;
    dispose();
  }

  void _onAnimTick() {
    if (!_node._isActiveInTree || !_node.renderObject.attached) return;
    final driver = _animDriver!;
    final fieldValues = <TransitionField, Object?>{};
    var themeAnimationMask = FieldMask.empty;
    final held = _node.pressed ? null : _press;
    for (final field in driver.activeFields) {
      final anim = driver.animationOf(field);
      if (anim == null) continue;
      fieldValues[field] = anim.currentValue();
      if (held?.containsKey(field) == true && anim.progress >= _minPressProgress) {
        _painted = .setBit(_painted, field.index);
      }
      if (anim.isThemeMode) {
        themeAnimationMask = .setBit(themeAnimationMask, field.index);
      }
    }
    if (fieldValues.isNotEmpty) _commitSample(fieldValues, themeAnimationMask);
    // 达标字段先绘制一帧，期间即使重建也不退色。下一帧按本次身份归还，不依赖轨道是否还在。
    if (held != null && _painted.isNotEmpty) {
      SchedulerBinding.instance.scheduleFrameCallback((_) {
        if (!identical(_press, held) || !_node._isActiveInTree) return;
        for (final field in _painted.fields) {
          held.remove(field);
        }
        _painted = .empty;
        _node._requestInput();
      });
    }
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
      _releaseIfIdle();
    });
  }

  void _updateTickerMode() {
    final value = _tickerModeNotifier?.value ?? TickerModeData.fallback;
    _animDriver?.tickerMode = value;
    _keyframeRunner?.tickerMode = value;
  }

  /// 两条时间线共用一份订阅。时钟开始前取得当前模式，最后一个停表后立即解绑。
  void _syncTickerSource() {
    final running = _running;
    final source = running && _node._isActiveInTree ? TickerMode.getValuesNotifier(_node) : null;
    if (!identical(source, _tickerModeNotifier)) {
      _tickerModeNotifier?.removeListener(_updateTickerMode);
      _tickerModeNotifier = source;
      source?.addListener(_updateTickerMode);
    }
    _updateTickerMode();
    if (!running) {
      final onIdle = _onIdle;
      _onIdle = null;
      onIdle?.call();
      // 主题覆盖在帧末清除时，过渡可能仍在播放。最后一个字段停表后再检查一次。
      if (_node._isActiveInTree) _releaseIfIdle();
    }
  }

  /// 第一个有效过渡才创建驱动。
  StyleAnimationDriver _ensureAnimDriver() {
    final existing = _animDriver;
    if (existing != null) return existing;
    assert(++BenchmarkProbe.animDriverInstantiateCount > 0);
    return _animDriver = StyleAnimationDriver(onTick: _onAnimTick, onActivity: _syncTickerSource);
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
        if (_press?.containsKey(field) == true && !_node.pressed) return _node._requestInput();
        _animDriver!.cancelAnimation(field);
      }
    }
    _commitSample(values);
  }

  /// 起点是 auto 就读当前布局，终点是 auto 才额外测量目标约束。两轴共用一次回报。
  /// 只认仍然有效的动画实例与目标，防止换向、重挂或撤销后旧尺寸回写。
  void _scheduleMeasurement(RenderDiv box) {
    final driver = _animDriver;
    if (driver == null) return;
    final width = driver.animationOf(.width), height = driver.animationOf(.height);
    final w = width != null && width.needsLengthSnapshot;
    final h = height != null && height.needsLengthSnapshot;
    if (!w && !h) {
      box.cancelMeasurement();
      return;
    }
    final expected = target;
    final measureTarget = (w && width.to == null) || (h && height.to == null);
    box.measureOnLayout(measureTarget ? expected : null, (current, natural) {
      if (!_node._isActiveInTree || !identical(target, expected)) return;
      if (w && identical(width, driver.animationOf(.width))) {
        width.replaceNullLerpEndpoint(.pixels(width.from == null ? current.width : natural.width));
      }
      if (h && identical(height, driver.animationOf(.height))) {
        height.replaceNullLerpEndpoint(.pixels(height.from == null ? current.height : natural.height));
      }
    });
  }

  void stop() {
    _endPress();
    _pendingThemeTransition = null;
    _animDriver?.cancelAll();
    _keyframeRunner?.reset();
    _tickerModeNotifier?.removeListener(_updateTickerMode);
    _tickerModeNotifier = null;
  }

  void dispose() {
    _endPress();
    _tickerModeNotifier?.removeListener(_updateTickerMode);
    _tickerModeNotifier = null;
    _animDriver?.dispose();
    _keyframeRunner?.dispose();
  }
}
