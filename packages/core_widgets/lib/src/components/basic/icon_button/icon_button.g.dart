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
        $self.rounded == other.rounded;
  }

  @override
  int get hashCode {
    final $self = this as IconButtonThemeData;
    return Object.hash(
      runtimeType,
      $self.size.hashCode,
      $self.iconSize.hashCode,
      $self.rounded.hashCode,
    );
  }

  IconButtonThemeData copyWith({
    Object? size = $absent,
    Object? iconSize = $absent,
    Object? rounded = $absent,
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
    );
  }

  @override
  IconButtonThemeData merge(IconButtonThemeData? other) {
    final $self = this as IconButtonThemeData;
    if (other == null) return $self;

    return IconButtonThemeData(
      size: other.size ?? $self.size,
      iconSize: other.iconSize ?? $self.iconSize,
      rounded: other.rounded ?? $self.rounded,
    );
  }
}
