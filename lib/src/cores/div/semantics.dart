import 'dart:ui' show Locale, SemanticsRole, TextDirection;

import 'package:flutter/foundation.dart' show VoidCallback, immutable, internal;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import 'package:el_annotation/el_annotation.dart' show $absent;

/// ElView 的语义属性与语义树边界策略。
@immutable
final class ElSemantics {
  /// 创建视图语义声明。
  ///
  /// 便利参数（`label`、`button`、`onTap` 等）是 [properties] 的简写形态，
  /// 两者**互斥**：简单场景用便利参数，完整能力直接传 [SemanticsProperties]。
  /// 便利构造参与 `==` 的逐字段结构比较——build 内联 `ElSemantics(label: ...)`
  /// 每次 rebuild 都是新实例，靠结构等值挡住 render 侧无谓的语义树失效。
  ElSemantics({
    this.container = false,
    this.explicitChildNodes = false,
    this.exclude = false,
    this.mergeDescendants = false,
    this.blockUserActions = false,
    bool? blockPreviousSemantics,
    this.indexInParent,
    this.localeForSubtree,
    SemanticsProperties? properties,
    String? label,
    String? hint,
    String? value,
    SemanticsRole? role,
    bool? button,
    bool? link,
    Uri? linkUrl,
    bool? image,
    bool? header,
    bool? enabled,
    bool? selected,
    bool? checked,
    bool? toggled,
    bool? expanded,
    TextDirection? textDirection,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) : blockPreviousSemantics = blockPreviousSemantics ?? false,
       _declaresSiblingBlocking = blockPreviousSemantics != null,
       assert(
         properties == null ||
             (label == null &&
                 hint == null &&
                 value == null &&
                 role == null &&
                 button == null &&
                 link == null &&
                 linkUrl == null &&
                 image == null &&
                 header == null &&
                 enabled == null &&
                 selected == null &&
                 checked == null &&
                 toggled == null &&
                 expanded == null &&
                 textDirection == null &&
                 onTap == null &&
                 onLongPress == null),
         'properties 与便利参数互斥：完整能力用 properties，简单场景用便利参数。',
       ),
       properties =
           properties ??
           SemanticsProperties(
             label: label,
             hint: hint,
             value: value,
             role: role,
             button: button,
             link: link,
             linkUrl: linkUrl,
             image: image,
             header: header,
             enabled: enabled,
             selected: selected,
             checked: checked,
             toggled: toggled,
             expanded: expanded,
             textDirection: textDirection,
             onTap: onTap,
             onLongPress: onLongPress,
           ) {
    _propertyKey = properties == null ? _keyOf(this.properties) : null;
  }

  /// 建立独立语义节点；ElView 的容器边界覆盖可见盒，不包含外边距。
  final bool container;

  /// 要求后代使用自己的语义节点。
  final bool explicitChildNodes;

  /// 从语义树中排除当前节点及后代。
  final bool exclude;

  /// 将后代语义合并到当前独立语义节点。
  final bool mergeDescendants;

  /// 屏蔽子树内与指针相关的语义操作。
  final bool blockUserActions;

  /// 屏蔽同一边界内先绘制的兄弟语义。
  ///
  /// 动态切换时始终传入当前布尔值，包含关闭时的 false，以保留子内容状态。
  final bool blockPreviousSemantics;

  // 显式的 false 也保留阻断宿主，避免后续切换时重挂内容。
  final bool _declaresSiblingBlocking;

  /// 当前节点在父语义子节点中的顺序。
  final int? indexInParent;

  /// 覆写子树的语言环境。
  final Locale? localeForSubtree;

  /// Flutter 的完整节点语义属性。
  final SemanticsProperties properties;

  // 构造结束前派生便利比较键，和完整 properties 的哈希共用一份字段定义。
  late final Object? _propertyKey;

  Object get _strategyKey => (
    container,
    explicitChildNodes,
    exclude,
    mergeDescendants,
    blockUserActions,
    blockPreviousSemantics,
    indexInParent,
    localeForSubtree,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElSemantics &&
          _strategyKey == other._strategyKey &&
          (identical(properties, other.properties) || (_propertyKey != null && _propertyKey == other._propertyKey));

  @override
  int get hashCode => Object.hash(_strategyKey, _propertyKey ?? _keyOf(properties));

  // 完整声明也使用同一组字段生成哈希，兼容复用便利声明的 properties 对象。
  static Object _keyOf(SemanticsProperties p) => (
    p.label,
    p.hint,
    p.value,
    p.role,
    p.button,
    p.link,
    p.linkUrl,
    p.image,
    p.header,
    p.enabled,
    p.selected,
    p.checked,
    p.toggled,
    p.expanded,
    p.textDirection,
    p.onTap,
    p.onLongPress,
  );
}

/// 仅供内部 Element 判断是否需要稳定的兄弟阻断宿主。
@internal
bool declaresSiblingBlocking(ElSemantics semantics) => semantics._declaresSiblingBlocking;

/// 复制与合并视图的语义树边界配置。
extension ElSemanticsExt on ElSemantics {
  ElSemantics copyWith({
    Object? container,
    Object? explicitChildNodes,
    Object? exclude,
    Object? mergeDescendants,
    Object? blockUserActions,
    Object? blockPreviousSemantics,
    Object? indexInParent = $absent,
    Object? localeForSubtree = $absent,
  }) {
    return ElSemantics(
      container: container == null ? this.container : container as bool,
      explicitChildNodes: explicitChildNodes == null ? this.explicitChildNodes : explicitChildNodes as bool,
      exclude: exclude == null ? this.exclude : exclude as bool,
      mergeDescendants: mergeDescendants == null ? this.mergeDescendants : mergeDescendants as bool,
      blockUserActions: blockUserActions == null ? this.blockUserActions : blockUserActions as bool,
      blockPreviousSemantics: blockPreviousSemantics == null
          ? (_declaresSiblingBlocking ? this.blockPreviousSemantics : null)
          : blockPreviousSemantics as bool,
      indexInParent: identical(indexInParent, $absent) ? this.indexInParent : indexInParent as int?,
      localeForSubtree: identical(localeForSubtree, $absent) ? this.localeForSubtree : localeForSubtree as Locale?,
    );
  }

  ElSemantics merge([ElSemantics? other]) {
    if (other == null) return this;
    return ElSemantics(
      container: other.container,
      explicitChildNodes: other.explicitChildNodes,
      exclude: other.exclude,
      mergeDescendants: other.mergeDescendants,
      blockUserActions: other.blockUserActions,
      blockPreviousSemantics: other._declaresSiblingBlocking ? other.blockPreviousSemantics : null,
      indexInParent: other.indexInParent ?? indexInParent,
      localeForSubtree: other.localeForSubtree ?? localeForSubtree,
    );
  }
}
