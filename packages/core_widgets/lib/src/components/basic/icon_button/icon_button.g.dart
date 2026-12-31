// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'icon_button.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$IconButtonThemeData implements ElMergeModel<IconButtonThemeData> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! IconButtonThemeData || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as IconButtonThemeData;
    return $self.size == other.size &&
        $self.iconSize == other.iconSize &&
        $self.rounded == other.rounded &&
        $self.style == other.style;
  }

  @override
  int get hashCode {
    final $self = this as IconButtonThemeData;
    return Object.hash(
      runtimeType,
      $self.size.hashCode,
      $self.iconSize.hashCode,
      $self.rounded.hashCode,
      $self.style.hashCode,
    );
  }

  IconButtonThemeData copyWith({
    Object? size = $absent,
    Object? iconSize = $absent,
    Object? rounded = $absent,
    Object? style = $absent,
  }) {
    final $self = this as IconButtonThemeData;
    return IconButtonThemeData(
      size: identical(size, $absent) ? $self.size : (size as num?)?.toDouble(),
      iconSize: identical(iconSize, $absent)
          ? $self.iconSize
          : (iconSize as num?)?.toDouble(),
      rounded: identical(rounded, $absent)
          ? $self.rounded
          : (rounded as num?)?.toDouble(),
      style: identical(style, $absent) ? $self.style : style as Style?,
    );
  }

  @override
  IconButtonThemeData merge(IconButtonThemeData? other) {
    final $self = this as IconButtonThemeData;
    if (other == null) return $self;
    final $style = other.style;

    return IconButtonThemeData(
      size: other.size ?? $self.size,
      iconSize: other.iconSize ?? $self.iconSize,
      rounded: other.rounded ?? $self.rounded,
      style: $self.style == null
          ? $style
          : ($style == null ? $self.style : $self.style!.merge($style)),
    );
  }
}
