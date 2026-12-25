import 'dart:ui' show Locale, SemanticsRole, TextDirection;

import 'package:flutter/foundation.dart' show VoidCallback, immutable, internal;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import 'package:el_annotation/el_annotation.dart' show $absent;

/// 便利参数本身就是结构比较键，无需先构建 Flutter 属性。
typedef _SemanticsFields = ({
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
});

/// Div 的语义属性与语义树边界策略。
@immutable
final class Semantics {
  /// 创建视图语义声明。
  ///
  /// 便利参数（`label`、`button`、`onTap` 等）是 [properties] 的简写形态，
  /// 两者**互斥**：简单场景用便利参数，完整能力直接传 [SemanticsProperties]。
  /// 静态声明可写为 `const Semantics(label: '提交', button: true)`。
  /// 动态便利参数逐字段比较，避免内容相同的声明触发语义树更新。
  const Semantics({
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
       assert(linkUrl == null || link == true, '设置 linkUrl 时必须同时设置 link: true。'),
       _properties = properties,
       _fields = properties == null
           ? (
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
             )
           : null;

  /// 建立独立语义节点；Div 的容器边界覆盖可见盒，不包含外边距。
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

  final SemanticsProperties? _properties;
  final _SemanticsFields? _fields;
  static final _resolved = Expando<SemanticsProperties>('Div semantics properties');

  /// Flutter 的完整节点语义属性。显式属性原样返回，便利参数仅在首次读取时转换。
  SemanticsProperties get properties => _properties ?? (_resolved[this] ??= _buildProperties(_fields!));

  static SemanticsProperties _buildProperties(_SemanticsFields fields) => SemanticsProperties(
    label: fields.label,
    hint: fields.hint,
    value: fields.value,
    role: fields.role,
    button: fields.button,
    link: fields.link,
    linkUrl: fields.linkUrl,
    image: fields.image,
    header: fields.header,
    enabled: fields.enabled,
    selected: fields.selected,
    checked: fields.checked,
    toggled: fields.toggled,
    expanded: fields.expanded,
    textDirection: fields.textDirection,
    onTap: fields.onTap,
    onLongPress: fields.onLongPress,
  );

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
      identical(this, other) || other is Semantics && _strategyKey == other._strategyKey && _sameProperties(other);

  /// 仅显式复用便利声明已生成的属性时，两种声明才能相等；比较本身不触发转换。
  bool _sameProperties(Semantics other) {
    if (_fields != null && other._fields != null) return _fields == other._fields;
    return identical(_properties ?? _resolved[this], other._properties ?? _resolved[other]);
  }

  @override
  int get hashCode => Object.hash(_strategyKey, _fields ?? _keyOf(_properties!));

  // 完整声明也使用同一组字段生成哈希，兼容复用便利声明的 properties 对象。
  static _SemanticsFields _keyOf(SemanticsProperties p) => (
    label: p.label,
    hint: p.hint,
    value: p.value,
    role: p.role,
    button: p.button,
    link: p.link,
    linkUrl: p.linkUrl,
    image: p.image,
    header: p.header,
    enabled: p.enabled,
    selected: p.selected,
    checked: p.checked,
    toggled: p.toggled,
    expanded: p.expanded,
    textDirection: p.textDirection,
    onTap: p.onTap,
    onLongPress: p.onLongPress,
  );
}

/// 仅供内部 Element 判断是否需要稳定的兄弟阻断宿主。
@internal
bool declaresSiblingBlocking(Semantics semantics) => semantics._declaresSiblingBlocking;

/// 复制与合并视图的语义树边界配置。
extension SemanticsExt on Semantics {
  Semantics copyWith({
    Object? container,
    Object? explicitChildNodes,
    Object? exclude,
    Object? mergeDescendants,
    Object? blockUserActions,
    Object? blockPreviousSemantics,
    Object? indexInParent = $absent,
    Object? localeForSubtree = $absent,
  }) {
    return Semantics(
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

  Semantics merge([Semantics? other]) {
    if (other == null) return this;
    return Semantics(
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
