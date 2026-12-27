import 'package:flutter/animation.dart' show Curve;

import '../../../../styles/style/resolved.dart';
import '../../../../styles/style/style.dart';
import '../../../style/bit_mask.dart';
import '../animation/driver.dart';
import '../animation/field_animation.dart';
import '../../../style/field_spec.dart';
import '../../../style/builder.dart';

/// cascade tick 一帧的输出。
typedef CascadeTickResult = ({
  /// 本帧实际生效的 committed。
  ///
  /// - 未启动动画的字段：取 newTarget 值
  /// - 已启动动画的字段：保持 oldCommitted 值（driver 在 onTick 时单独更新）
  ResolvedStyle newCommitted,

  /// 本帧相对 oldCommitted 改变的字段（不含正在动画的字段）。
  FieldMask changedMask,
});

/// 比较已解析的快照并同步字段动画。不负责解析声明或查找父级。
class CascadeTick {
  const CascadeTick._();

  /// mount 首 commit 时 box 组内仍需 diff 的位：backdropFilter / filter——
  /// 它们从 null 变非 null 需要 `markNeedsCompositingBitsUpdate`（层结构变化，
  /// 与 layout/paint 脏位不同，新建 render 不天然携带）。
  static final FieldMask _mountFilters = FieldMask.or(
    FieldMask.bit(TransitionField.backdropFilter.index),
    FieldMask.bit(TransitionField.filter.index),
  );

  /// 无动画的提交共用同一差异计算。null 明确表示从未提交过，而非某个默认样式。
  static FieldMask diff(ResolvedStyle? previous, ResolvedStyle target, {bool hasConsumers = true}) {
    if (identical(previous, target)) return .empty;
    final first = previous == null;
    // 新盒子已有布局和绘制脏位；无后代、无滤镜时无需扫描任何字段。
    if (first && !hasConsumers && target.box.filter == null && target.box.backdropFilter == null) return .empty;
    final old = previous ?? ResolvedStyle.initial;
    final groups = _groups(old, target, mounting: first, hasConsumers: hasConsumers);
    if (groups.isEmpty) return .empty;
    var changed = FieldMask.empty;
    for (final field in groups.fields) {
      final spec = FieldSpecs.of(field);
      if (!_valuesEqual(spec.read(old), spec.read(target))) changed = .setBit(changed, field.index);
    }
    return changed;
  }

  /// 只比较发生变化的组。旧值被清除也算变化，不能只查看新声明的位图。
  static FieldMask _groups(
    ResolvedStyle oldCommitted,
    ResolvedStyle newTarget, {
    bool mounting = false,
    bool hasConsumers = true,
  }) {
    var iterMask = FieldMask.empty;
    if (!mounting || hasConsumers) {
      if (!identical(oldCommitted.textStyle, newTarget.textStyle) ||
          oldCommitted.textAlign != newTarget.textAlign ||
          oldCommitted.softWrap != newTarget.softWrap ||
          oldCommitted.textOverflow != newTarget.textOverflow ||
          oldCommitted.maxLines != newTarget.maxLines ||
          oldCommitted.textDecorationLine != newTarget.textDecorationLine ||
          oldCommitted.textBackgroundColor != newTarget.textBackgroundColor) {
        iterMask = textGroupMask;
      }
      if (!identical(oldCommitted.inheritedBox, newTarget.inheritedBox)) {
        iterMask = FieldMask.or(iterMask, inheritedBoxGroupMask);
      }
    }
    if (!identical(oldCommitted.box, newTarget.box)) {
      iterMask = FieldMask.or(iterMask, mounting ? _mountFilters : boxGroupMask);
    }
    return iterMask;
  }

  /// 仅对已有时间输入的节点同步动画。声明只用于取得有效时序，不再计算目标。
  static CascadeTickResult tick({
    required ResolvedStyle newTarget,
    required ResolvedStyle oldCommitted,
    required Style? style,
    required int state,
    required StyleAnimationDriver? driver,
    Duration? forceTransitionDuration,
    Curve? forceTransitionCurve,
    FieldMask inheritedThemeAnimationMask = FieldMask.empty,
    FieldMask keyframeAnimationMask = FieldMask.empty,
  }) {
    final iterMask = _groups(oldCommitted, newTarget);
    var changedMask = FieldMask.empty;
    ResolvedStyleBuilder? builder;

    // activeFields 是稳定快照。跳过的组已到达目标，不应继续旧动画。
    if (driver != null && driver.hasActiveAnimations) {
      for (final field in driver.activeFields) {
        if (!FieldMask.has(iterMask, field.index)) driver.cancelAnimation(field);
      }
    }

    final hasForce = forceTransitionDuration != null && forceTransitionCurve != null;
    final transitions = hasForce ? const <Transition>[] : _effectiveTransitions(style: style, state: state);

    for (final field in iterMask.fields) {
      final spec = FieldSpecs.of(field);

      final currentVal = spec.read(oldCommitted);
      final targetVal = spec.read(newTarget);

      if (_valuesEqual(currentVal, targetVal)) {
        driver?.cancelAnimation(field);
        continue;
      }

      // keyframe 动画钉住：字段由 keyframe runner 每帧直写 committed，普通
      // cascade 不接管——保持旧值（runner 紧随其后重采样）、不启动 transition、
      // 不进 changedMask（CSS：animation 层压过 normal 层，动画驱动的变化
      // 不触发 transition）。
      if (FieldMask.has(keyframeAnimationMask, field.index)) {
        driver?.cancelAnimation(field);
        spec.write(builder ??= ResolvedStyleBuilder.fromExisting(newTarget), currentVal);
        continue;
      }

      // 祖先 theme driver 已经给出本帧采样值：本节点只提交该采样，不能再套
      // 自己的 transition。否则每一帧都会用本地 duration/curve 从头启动，形成
      // currentColor 逐层变慢。只取消命中的字段，其他本地动画保持原时间线。
      if (FieldMask.has(inheritedThemeAnimationMask, field.index)) {
        driver?.cancelAnimation(field);
        changedMask = FieldMask.setBit(changedMask, field.index);
        continue;
      }
      final runningAnim = driver?.animationOf(field);
      if (runningAnim != null && _valuesEqual(runningAnim.to, targetVal)) {
        spec.write(builder ??= ResolvedStyleBuilder.fromExisting(newTarget), currentVal);
        continue;
      }

      final transition = _coveringTransition(transitions, field);
      // 主题切换覆盖局部过渡。零时长的主题必须在变量更新当帧提交颜色。
      final shouldAnimate = hasForce
          ? forceTransitionDuration > Duration.zero
          : transition != null && (transition.duration != Duration.zero || transition.delay != Duration.zero);

      if (shouldAnimate && !spec.isDiscrete && driver != null) {
        // 启动动画 → committed 通常保持旧声明；仅 auto 长度必须钉在快照后的
        // t=0 值，避免 builder 已带入其他新样式时重新按 auto 布局而跳帧。
        final animation = FieldAnimation(
          field: field,
          from: currentVal,
          to: targetVal,
          duration: hasForce ? forceTransitionDuration : transition!.duration,
          curve: hasForce ? forceTransitionCurve : transition!.curve,
          delay: hasForce ? Duration.zero : transition!.delay,
          isThemeMode: hasForce,
        );
        driver.startAnimation(animation);
        final pinsAutoLengthSnapshot =
            currentVal == null && (field == TransitionField.width || field == TransitionField.height);
        spec.write(
          builder ??= ResolvedStyleBuilder.fromExisting(newTarget),
          pinsAutoLengthSnapshot ? animation.currentValue() : currentVal,
        );
      } else {
        // 立即写新值
        driver?.cancelAnimation(field);
        changedMask = FieldMask.setBit(changedMask, field.index);
      }
    }

    return (newCommitted: builder == null ? newTarget : builder.build(), changedMask: changedMask);
  }

  /// 动画 tick 时批量更新所有字段 — 单次 builder + 单次 build。
  ///
  /// N 个活跃动画只需 1 个 ResolvedBox 拷贝（vs 旧逐字段 N 次拷贝）。返回的
  /// [changedMask] 不含未实际变化的字段（diff-safe）。全部等值时不分配
  /// builder（lazy alloc）。
  static (ResolvedStyle, FieldMask) writeFieldsFromAnimation({
    required ResolvedStyle oldCommitted,
    required Map<TransitionField, Object?> fieldValues,
  }) {
    ResolvedStyleBuilder? builder;
    var changed = FieldMask.empty;
    for (final entry in fieldValues.entries) {
      final spec = FieldSpecs.of(entry.key);
      final old = spec.read(oldCommitted);
      if (_valuesEqual(old, entry.value)) continue;
      builder ??= ResolvedStyleBuilder.fromExisting(oldCommitted);
      spec.write(builder, entry.value);
      changed = FieldMask.setBit(changed, entry.key.index);
    }
    if (builder == null) return (oldCommitted, changed);
    return (builder.build(), changed);
  }

  static bool _valuesEqual(Object? a, Object? b) => identical(a, b) || a == b;

  /// 按 cascade 优先级算 effective transitions。
  static List<Transition> _effectiveTransitions({required Style? style, required int state}) =>
      _effectiveVariantList(style: style, state: state, read: _readTransitions) ?? const <Transition>[];

  /// 按 cascade 优先级算 effective animations（CSS `animation-*` longhand
  /// 覆盖语义，取值链与 [_effectiveTransitions] 完全同构：变体声明的表整表
  /// 替换 base 表）。keyframe runner 每次 cascade 用它对齐声明。
  static List<Animation> effectiveAnimations({required Style? style, required int state}) =>
      _effectiveVariantList(style: style, state: state, read: _readAnimations) ?? const <Animation>[];

  static List<Transition>? _readTransitions(Style s) => s.transition;
  static List<Animation>? _readAnimations(Style s) => s.animation;

  /// longhand 列表字段（transition / animation）的统一变体覆盖链。
  static List<T>? _effectiveVariantList<T>({
    required Style? style,
    required int state,
    required List<T>? Function(Style) read,
  }) {
    if (style == null) return null;

    var result = read(style);
    for (final variant in StyleVariants.activeVariantsOf(style, state)) {
      result = read(variant) ?? result;
    }
    return result;
  }

  /// 找到覆盖某字段的**effective** transition（含变体 longhand 覆盖语义）。
  static Transition? firstCoveringTransition({
    required Style? style,
    required int state,
    required TransitionField field,
  }) => _coveringTransition(_effectiveTransitions(style: style, state: state), field);

  /// 后声明的过渡优先，包括显式声明的零时长过渡。
  static Transition? _coveringTransition(List<Transition> transitions, TransitionField field) {
    for (var i = transitions.length - 1; i >= 0; i--) {
      if (transitions[i].covers(field)) return transitions[i];
    }
    return null;
  }
}
