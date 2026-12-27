// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'menu.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$MenuStyle implements ElMergeModel<MenuStyle> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! MenuStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as MenuStyle;
    return $self.style == other.style &&
        $self.itemStyle == other.itemStyle &&
        $self.dividerStyle == other.dividerStyle &&
        $self.groupStyle == other.groupStyle &&
        $self.leadingStyle == other.leadingStyle &&
        $self.trailingStyle == other.trailingStyle &&
        $self.shortcutStyle == other.shortcutStyle &&
        $self.leadingGap == other.leadingGap &&
        $self.shortcutGap == other.shortcutGap &&
        $self.trailingGap == other.trailingGap &&
        $self.minShortcutWidth == other.minShortcutWidth &&
        $self.leadingPolicy == other.leadingPolicy &&
        $self.trailingPolicy == other.trailingPolicy &&
        $self.shortcutPolicy == other.shortcutPolicy &&
        $self.submenuOffset == other.submenuOffset &&
        $ElGenUtil.valueEquals($self.submenuIcon, other.submenuIcon) &&
        $ElGenUtil.valueEquals($self.selectedIcon, other.selectedIcon) &&
        $self.checkIndicator == other.checkIndicator;
  }

  @override
  int get hashCode {
    final $self = this as MenuStyle;
    return Object.hash(
      runtimeType,
      $self.style.hashCode,
      $self.itemStyle.hashCode,
      $self.dividerStyle.hashCode,
      $self.groupStyle.hashCode,
      $self.leadingStyle.hashCode,
      $self.trailingStyle.hashCode,
      $self.shortcutStyle.hashCode,
      $self.leadingGap.hashCode,
      $self.shortcutGap.hashCode,
      $self.trailingGap.hashCode,
      $self.minShortcutWidth.hashCode,
      $self.leadingPolicy.hashCode,
      $self.trailingPolicy.hashCode,
      $self.shortcutPolicy.hashCode,
      $self.submenuOffset.hashCode,
      $ElGenUtil.valueHash($self.submenuIcon),
      $ElGenUtil.valueHash($self.selectedIcon),
      $self.checkIndicator.hashCode,
    );
  }

  MenuStyle copyWith({
    Object? style = $absent,
    Object? itemStyle = $absent,
    Object? dividerStyle = $absent,
    Object? groupStyle = $absent,
    Object? leadingStyle = $absent,
    Object? trailingStyle = $absent,
    Object? shortcutStyle = $absent,
    Object? leadingGap = $absent,
    Object? shortcutGap = $absent,
    Object? trailingGap = $absent,
    Object? minShortcutWidth = $absent,
    Object? leadingPolicy = $absent,
    Object? trailingPolicy = $absent,
    Object? shortcutPolicy = $absent,
    Object? submenuOffset = $absent,
    Object? submenuIcon = $absent,
    Object? selectedIcon = $absent,
    Object? checkIndicator = $absent,
  }) {
    final $self = this as MenuStyle;
    return MenuStyle(
      style: identical(style, $absent) ? $self.style : style as Style?,
      itemStyle: identical(itemStyle, $absent) ? $self.itemStyle : itemStyle as Style?,
      dividerStyle: identical(dividerStyle, $absent) ? $self.dividerStyle : dividerStyle as Style?,
      groupStyle: identical(groupStyle, $absent) ? $self.groupStyle : groupStyle as Style?,
      leadingStyle: identical(leadingStyle, $absent) ? $self.leadingStyle : leadingStyle as Style?,
      trailingStyle: identical(trailingStyle, $absent) ? $self.trailingStyle : trailingStyle as Style?,
      shortcutStyle: identical(shortcutStyle, $absent) ? $self.shortcutStyle : shortcutStyle as Style?,
      leadingGap: identical(leadingGap, $absent) ? $self.leadingGap : (leadingGap as num?)?.toDouble(),
      shortcutGap: identical(shortcutGap, $absent) ? $self.shortcutGap : (shortcutGap as num?)?.toDouble(),
      trailingGap: identical(trailingGap, $absent) ? $self.trailingGap : (trailingGap as num?)?.toDouble(),
      minShortcutWidth: identical(minShortcutWidth, $absent)
          ? $self.minShortcutWidth
          : (minShortcutWidth as num?)?.toDouble(),
      leadingPolicy: identical(leadingPolicy, $absent) ? $self.leadingPolicy : leadingPolicy as MenuSlotPolicy?,
      trailingPolicy: identical(trailingPolicy, $absent) ? $self.trailingPolicy : trailingPolicy as MenuSlotPolicy?,
      shortcutPolicy: identical(shortcutPolicy, $absent) ? $self.shortcutPolicy : shortcutPolicy as MenuSlotPolicy?,
      submenuOffset: identical(submenuOffset, $absent) ? $self.submenuOffset : submenuOffset as Offset?,
      submenuIcon: identical(submenuIcon, $absent) ? $self.submenuIcon : submenuIcon,
      selectedIcon: identical(selectedIcon, $absent) ? $self.selectedIcon : selectedIcon,
      checkIndicator: identical(checkIndicator, $absent)
          ? $self.checkIndicator
          : checkIndicator as ({Widget Function(BuildContext, bool, bool) build, double width})?,
    );
  }

  @override
  MenuStyle merge(MenuStyle? other) {
    final $self = this as MenuStyle;
    if (other == null) return $self;
    final $style = other.style;
    final $itemStyle = other.itemStyle;
    final $dividerStyle = other.dividerStyle;
    final $groupStyle = other.groupStyle;
    final $leadingStyle = other.leadingStyle;
    final $trailingStyle = other.trailingStyle;
    final $shortcutStyle = other.shortcutStyle;

    return MenuStyle(
      style: $self.style == null ? $style : ($style == null ? $self.style : $self.style!.merge($style)),
      itemStyle: $self.itemStyle == null
          ? $itemStyle
          : ($itemStyle == null ? $self.itemStyle : $self.itemStyle!.merge($itemStyle)),
      dividerStyle: $self.dividerStyle == null
          ? $dividerStyle
          : ($dividerStyle == null ? $self.dividerStyle : $self.dividerStyle!.merge($dividerStyle)),
      groupStyle: $self.groupStyle == null
          ? $groupStyle
          : ($groupStyle == null ? $self.groupStyle : $self.groupStyle!.merge($groupStyle)),
      leadingStyle: $self.leadingStyle == null
          ? $leadingStyle
          : ($leadingStyle == null ? $self.leadingStyle : $self.leadingStyle!.merge($leadingStyle)),
      trailingStyle: $self.trailingStyle == null
          ? $trailingStyle
          : ($trailingStyle == null ? $self.trailingStyle : $self.trailingStyle!.merge($trailingStyle)),
      shortcutStyle: $self.shortcutStyle == null
          ? $shortcutStyle
          : ($shortcutStyle == null ? $self.shortcutStyle : $self.shortcutStyle!.merge($shortcutStyle)),
      leadingGap: other.leadingGap ?? $self.leadingGap,
      shortcutGap: other.shortcutGap ?? $self.shortcutGap,
      trailingGap: other.trailingGap ?? $self.trailingGap,
      minShortcutWidth: other.minShortcutWidth ?? $self.minShortcutWidth,
      leadingPolicy: other.leadingPolicy ?? $self.leadingPolicy,
      trailingPolicy: other.trailingPolicy ?? $self.trailingPolicy,
      shortcutPolicy: other.shortcutPolicy ?? $self.shortcutPolicy,
      submenuOffset: other.submenuOffset ?? $self.submenuOffset,
      submenuIcon: other.submenuIcon ?? $self.submenuIcon,
      selectedIcon: other.selectedIcon ?? $self.selectedIcon,
      checkIndicator: other.checkIndicator ?? $self.checkIndicator,
    );
  }
}
