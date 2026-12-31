// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'radio.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$RadioThemeData implements ElMergeModel<RadioThemeData> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! RadioThemeData || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as RadioThemeData;
    return $self.size == other.size &&
        $self.style == other.style &&
        $self.spacing == other.spacing;
  }

  @override
  int get hashCode {
    final $self = this as RadioThemeData;
    return Object.hash(
      runtimeType,
      $self.size.hashCode,
      $self.style.hashCode,
      $self.spacing.hashCode,
    );
  }

  RadioThemeData copyWith({
    Object? size = $absent,
    Object? style = $absent,
    Object? spacing = $absent,
  }) {
    final $self = this as RadioThemeData;
    return RadioThemeData(
      size: identical(size, $absent) ? $self.size : (size as num?)?.toDouble(),
      style: identical(style, $absent) ? $self.style : style as Style?,
      spacing: identical(spacing, $absent)
          ? $self.spacing
          : (spacing as num?)?.toDouble(),
    );
  }

  @override
  RadioThemeData merge(RadioThemeData? other) {
    final $self = this as RadioThemeData;
    if (other == null) return $self;
    final $style = other.style;

    return RadioThemeData(
      size: other.size ?? $self.size,
      style: $self.style == null
          ? $style
          : ($style == null ? $self.style : $self.style!.merge($style)),
      spacing: other.spacing ?? $self.spacing,
    );
  }
}
