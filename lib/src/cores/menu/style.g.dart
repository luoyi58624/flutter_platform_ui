// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'style.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$ElMenuStyle implements ElMergeModel<ElMenuStyle> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ElMenuStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ElMenuStyle;
    return $self.style == other.style &&
        $self.itemStyle == other.itemStyle &&
        $self.dividerStyle == other.dividerStyle &&
        $self.leadingStyle == other.leadingStyle &&
        $self.trailingStyle == other.trailingStyle &&
        $self.shortcutStyle == other.shortcutStyle &&
        $self.leadingGap == other.leadingGap &&
        $self.shortcutGap == other.shortcutGap &&
        $self.minShortcutWidth == other.minShortcutWidth &&
        $self.leadingPolicy == other.leadingPolicy &&
        $self.trailingPolicy == other.trailingPolicy &&
        $self.shortcutPolicy == other.shortcutPolicy &&
        $self.submenuOffset == other.submenuOffset &&
        $ElGenUtil.valueEquals($self.submenuIcon, other.submenuIcon);
  }

  @override
  int get hashCode {
    final $self = this as ElMenuStyle;
    return Object.hash(
      runtimeType,
      $self.style.hashCode,
      $self.itemStyle.hashCode,
      $self.dividerStyle.hashCode,
      $self.leadingStyle.hashCode,
      $self.trailingStyle.hashCode,
      $self.shortcutStyle.hashCode,
      $self.leadingGap.hashCode,
      $self.shortcutGap.hashCode,
      $self.minShortcutWidth.hashCode,
      $self.leadingPolicy.hashCode,
      $self.trailingPolicy.hashCode,
      $self.shortcutPolicy.hashCode,
      $self.submenuOffset.hashCode,
      $ElGenUtil.valueHash($self.submenuIcon),
    );
  }

  ElMenuStyle copyWith({
    Object? style = $absent,
    Object? itemStyle = $absent,
    Object? dividerStyle = $absent,
    Object? leadingStyle = $absent,
    Object? trailingStyle = $absent,
    Object? shortcutStyle = $absent,
    Object? leadingGap = $absent,
    Object? shortcutGap = $absent,
    Object? minShortcutWidth = $absent,
    Object? leadingPolicy = $absent,
    Object? trailingPolicy = $absent,
    Object? shortcutPolicy = $absent,
    Object? submenuOffset = $absent,
    Object? submenuIcon = $absent,
  }) {
    final $self = this as ElMenuStyle;
    return ElMenuStyle(
      style: identical(style, $absent) ? $self.style : style as ElStyle?,
      itemStyle: identical(itemStyle, $absent)
          ? $self.itemStyle
          : itemStyle as ElStyle?,
      dividerStyle: identical(dividerStyle, $absent)
          ? $self.dividerStyle
          : dividerStyle as ElStyle?,
      leadingStyle: identical(leadingStyle, $absent)
          ? $self.leadingStyle
          : leadingStyle as ElStyle?,
      trailingStyle: identical(trailingStyle, $absent)
          ? $self.trailingStyle
          : trailingStyle as ElStyle?,
      shortcutStyle: identical(shortcutStyle, $absent)
          ? $self.shortcutStyle
          : shortcutStyle as ElStyle?,
      leadingGap: identical(leadingGap, $absent)
          ? $self.leadingGap
          : (leadingGap as num?)?.toDouble(),
      shortcutGap: identical(shortcutGap, $absent)
          ? $self.shortcutGap
          : (shortcutGap as num?)?.toDouble(),
      minShortcutWidth: identical(minShortcutWidth, $absent)
          ? $self.minShortcutWidth
          : (minShortcutWidth as num?)?.toDouble(),
      leadingPolicy: identical(leadingPolicy, $absent)
          ? $self.leadingPolicy
          : leadingPolicy as ElMenuSlotPolicy?,
      trailingPolicy: identical(trailingPolicy, $absent)
          ? $self.trailingPolicy
          : trailingPolicy as ElMenuSlotPolicy?,
      shortcutPolicy: identical(shortcutPolicy, $absent)
          ? $self.shortcutPolicy
          : shortcutPolicy as ElMenuSlotPolicy?,
      submenuOffset: identical(submenuOffset, $absent)
          ? $self.submenuOffset
          : submenuOffset as Offset?,
      submenuIcon: identical(submenuIcon, $absent)
          ? $self.submenuIcon
          : submenuIcon,
    );
  }

  @override
  ElMenuStyle merge(ElMenuStyle? other) {
    final $self = this as ElMenuStyle;
    if (other == null) return $self;
    final $style = other.style;
    final $itemStyle = other.itemStyle;
    final $dividerStyle = other.dividerStyle;
    final $leadingStyle = other.leadingStyle;
    final $trailingStyle = other.trailingStyle;
    final $shortcutStyle = other.shortcutStyle;

    return ElMenuStyle(
      style: $self.style == null
          ? $style
          : ($style == null ? $self.style : $self.style!.merge($style)),
      itemStyle: $self.itemStyle == null
          ? $itemStyle
          : ($itemStyle == null
                ? $self.itemStyle
                : $self.itemStyle!.merge($itemStyle)),
      dividerStyle: $self.dividerStyle == null
          ? $dividerStyle
          : ($dividerStyle == null
                ? $self.dividerStyle
                : $self.dividerStyle!.merge($dividerStyle)),
      leadingStyle: $self.leadingStyle == null
          ? $leadingStyle
          : ($leadingStyle == null
                ? $self.leadingStyle
                : $self.leadingStyle!.merge($leadingStyle)),
      trailingStyle: $self.trailingStyle == null
          ? $trailingStyle
          : ($trailingStyle == null
                ? $self.trailingStyle
                : $self.trailingStyle!.merge($trailingStyle)),
      shortcutStyle: $self.shortcutStyle == null
          ? $shortcutStyle
          : ($shortcutStyle == null
                ? $self.shortcutStyle
                : $self.shortcutStyle!.merge($shortcutStyle)),
      leadingGap: other.leadingGap ?? $self.leadingGap,
      shortcutGap: other.shortcutGap ?? $self.shortcutGap,
      minShortcutWidth: other.minShortcutWidth ?? $self.minShortcutWidth,
      leadingPolicy: other.leadingPolicy ?? $self.leadingPolicy,
      trailingPolicy: other.trailingPolicy ?? $self.trailingPolicy,
      shortcutPolicy: other.shortcutPolicy ?? $self.shortcutPolicy,
      submenuOffset: other.submenuOffset ?? $self.submenuOffset,
      submenuIcon: other.submenuIcon ?? $self.submenuIcon,
    );
  }
}
