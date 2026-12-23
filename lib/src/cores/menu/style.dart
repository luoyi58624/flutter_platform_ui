import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElFieldGenerator, ElMergeModel, ElModelGenerator;
import 'package:flutter/widgets.dart';

import '../div/index.dart' show ElStyle;

part 'style.g.dart';

/// 同一层菜单中，缺少内容的行如何为该列留白。
enum ElMenuSlotPolicy {
  /// 始终保留该列。
  always,

  /// 仅当本层至少一项有内容时统一保留。
  auto,

  /// 只在有内容的行显示该列。
  none,
}

/// 菜单面板及所有子菜单共享的样式。未指定的列策略默认为 [ElMenuSlotPolicy.auto]。
@ElModelGenerator.copy()
@immutable
class ElMenuStyle with _$ElMenuStyle {
  const ElMenuStyle({
    this.style,
    this.itemStyle,
    this.dividerStyle,
    this.leadingStyle,
    this.trailingStyle,
    this.shortcutStyle,
    this.leadingGap,
    this.shortcutGap,
    this.minShortcutWidth,
    this.leadingPolicy,
    this.trailingPolicy,
    this.shortcutPolicy,
    this.submenuOffset,
    this.submenuIcon,
  }) : assert(leadingGap == null || leadingGap >= 0),
       assert(shortcutGap == null || shortcutGap >= 0),
       assert(minShortcutWidth == null || minShortcutWidth >= 0);

  /// 面板外观及可继承的文字样式。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? style;

  /// 行样式。通过 onFocus、onSelected 和 onDisabled 定义各状态外观。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? itemStyle;

  /// 分割线样式。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? dividerStyle;

  /// 前缀槽样式。使用固定宽度，省略时取图标大小，默认 16。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? leadingStyle;

  /// 后缀槽样式，宽度规则与 [leadingStyle] 相同。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? trailingStyle;

  /// 快捷键文字样式。
  @ElFieldGenerator(useMerge: true)
  final ElStyle? shortcutStyle;

  /// 前缀和标题之间的间距。
  final double? leadingGap;

  /// 标题和快捷键之间的最小间距。
  final double? shortcutGap;

  /// 快捷键列最小宽度，包含 [shortcutGap]。
  final double? minShortcutWidth;

  final ElMenuSlotPolicy? leadingPolicy;
  final ElMenuSlotPolicy? trailingPolicy;
  final ElMenuSlotPolicy? shortcutPolicy;

  /// 子菜单相对父行的偏移，水平负值表示向内覆盖父菜单边缘。
  final Offset? submenuOffset;

  /// 有子菜单且未设置后缀时使用的图标。
  final Object? submenuIcon;
}
