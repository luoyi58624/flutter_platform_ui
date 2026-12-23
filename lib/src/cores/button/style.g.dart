// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'style.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$ElButtonStyle implements ElMergeModel<ElButtonStyle> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ElButtonStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ElButtonStyle;
    return $self.style == other.style &&
        $self.spacing == other.spacing &&
        $self.blockMinHeight == other.blockMinHeight;
  }

  @override
  int get hashCode {
    final $self = this as ElButtonStyle;
    return Object.hash(
      runtimeType,
      $self.style.hashCode,
      $self.spacing.hashCode,
      $self.blockMinHeight.hashCode,
    );
  }

  ElButtonStyle copyWith({
    Object? style = $absent,
    Object? spacing = $absent,
    Object? blockMinHeight = $absent,
  }) {
    final $self = this as ElButtonStyle;
    return ElButtonStyle(
      style: identical(style, $absent) ? $self.style : style as ElStyle?,
      spacing: identical(spacing, $absent)
          ? $self.spacing
          : (spacing as num?)?.toDouble(),
      blockMinHeight: identical(blockMinHeight, $absent)
          ? $self.blockMinHeight
          : (blockMinHeight as num?)?.toDouble(),
    );
  }

  @override
  ElButtonStyle merge(ElButtonStyle? other) {
    final $self = this as ElButtonStyle;
    if (other == null) return $self;
    final $style = other.style;

    return ElButtonStyle(
      style: $self.style == null
          ? $style
          : ($style == null ? $self.style : $self.style!.merge($style)),
      spacing: other.spacing ?? $self.spacing,
      blockMinHeight: other.blockMinHeight ?? $self.blockMinHeight,
    );
  }
}
