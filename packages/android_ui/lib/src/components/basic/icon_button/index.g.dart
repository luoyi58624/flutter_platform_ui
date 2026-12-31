// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'index.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$AndroidIconButtonThemeData on IconButtonThemeData {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! AndroidIconButtonThemeData ||
        runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as AndroidIconButtonThemeData;
    return super == other &&
        $self.rippleRadius == other.rippleRadius &&
        $self.hoverRadius == other.hoverRadius;
  }

  @override
  int get hashCode {
    final $self = this as AndroidIconButtonThemeData;
    return Object.hash(
      super.hashCode,
      $self.rippleRadius.hashCode,
      $self.hoverRadius.hashCode,
    );
  }

  @override
  AndroidIconButtonThemeData copyWith({
    Object? size = $absent,
    Object? iconSize = $absent,
    Object? rounded = $absent,
    Object? style = $absent,
    Object? rippleRadius = $absent,
    Object? hoverRadius = $absent,
  }) {
    final $self = this as AndroidIconButtonThemeData;
    return AndroidIconButtonThemeData(
      size: identical(size, $absent) ? $self.size : (size as num?)?.toDouble(),
      iconSize: identical(iconSize, $absent)
          ? $self.iconSize
          : (iconSize as num?)?.toDouble(),
      rounded: identical(rounded, $absent)
          ? $self.rounded
          : (rounded as num?)?.toDouble(),
      style: identical(style, $absent) ? $self.style : style as Style?,
      rippleRadius: identical(rippleRadius, $absent)
          ? $self.rippleRadius
          : (rippleRadius as num?)?.toDouble(),
      hoverRadius: identical(hoverRadius, $absent)
          ? $self.hoverRadius
          : (hoverRadius as num?)?.toDouble(),
    );
  }

  @override
  AndroidIconButtonThemeData merge(IconButtonThemeData? other) {
    final $self = this as AndroidIconButtonThemeData;
    if (other == null) return $self;
    final $style = other.style;
    final $AndroidIconButtonThemeData = other is AndroidIconButtonThemeData
        ? other
        : null;

    return AndroidIconButtonThemeData(
      size: other.size ?? $self.size,
      iconSize: other.iconSize ?? $self.iconSize,
      rounded: other.rounded ?? $self.rounded,
      style: $self.style == null
          ? $style
          : ($style == null ? $self.style : $self.style!.merge($style)),
      rippleRadius:
          $AndroidIconButtonThemeData?.rippleRadius ?? $self.rippleRadius,
      hoverRadius:
          $AndroidIconButtonThemeData?.hoverRadius ?? $self.hoverRadius,
    );
  }
}
