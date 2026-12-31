import 'dart:ui' show TextDirection;

import 'package:flutter/rendering.dart' show RenderSemanticsAnnotations, SemanticsConfiguration;

import 'semantics.dart';

/// Div 语义配置：复用官方属性与动作映射，应用语义树策略。
abstract final class DivSemanticsConfiguration {
  // 只缓存实际使用的显式声明；适配对象不加入渲染树，动作始终绑定原 properties。
  static final _annotations = Expando<RenderSemanticsAnnotations>('Div semantics');

  /// 排除语义时，同时停止读取自身文本和遍历后代。
  static bool excludesChildren(Semantics? semantics) => semantics?.exclude ?? false;

  /// 复用官方属性与动作映射，在内容语义上应用语义树策略。
  static void apply(
    SemanticsConfiguration config, {
    required Semantics? semantics,
    required TextDirection? textDirection,
  }) {
    if (excludesChildren(semantics)) return;
    final props = semantics?.properties;
    if (semantics != null && props != null) {
      final annotation = _annotations[semantics] ??= RenderSemanticsAnnotations(
        properties: props,
        explicitChildNodes: semantics.explicitChildNodes,
        blockUserActions: semantics.blockUserActions,
        localeForSubtree: semantics.localeForSubtree,
      );
      // 共享声明可用于方向不同的视图；方向随当前宿主，动作仍读取不可变的原声明。
      final hasText =
          props.label != null ||
          props.attributedLabel != null ||
          props.value != null ||
          props.attributedValue != null ||
          props.increasedValue != null ||
          props.attributedIncreasedValue != null ||
          props.decreasedValue != null ||
          props.attributedDecreasedValue != null ||
          props.hint != null ||
          props.attributedHint != null ||
          props.tooltip != null;
      annotation.textDirection = props.textDirection ?? (hasText ? textDirection ?? TextDirection.ltr : null);
      annotation.describeSemanticsConfiguration(config);
      if (semantics.indexInParent case final index?) config.indexInParent = index;
    }
    final needsBoundary =
        (semantics?.container ?? false) || (semantics?.mergeDescendants ?? false) || config.hasBeenAnnotated;
    if (needsBoundary) config.isSemanticBoundary = true;
    if (semantics?.mergeDescendants ?? false) config.isMergingSemanticsOfDescendants = true;
  }
}
