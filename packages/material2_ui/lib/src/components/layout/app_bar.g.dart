// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_bar.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$M2AppBarThemeData implements ElMergeModel<M2AppBarThemeData> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! M2AppBarThemeData || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as M2AppBarThemeData;
    return $self.style == other.style &&
        $self.centerTitle == other.centerTitle &&
        $self.statusBarShadow == other.statusBarShadow &&
        $self.elevation == other.elevation &&
        $self.scrolledUnderElevation == other.scrolledUnderElevation;
  }

  @override
  int get hashCode {
    final $self = this as M2AppBarThemeData;
    return Object.hash(
      runtimeType,
      $self.style.hashCode,
      $self.centerTitle.hashCode,
      $self.statusBarShadow.hashCode,
      $self.elevation.hashCode,
      $self.scrolledUnderElevation.hashCode,
    );
  }

  M2AppBarThemeData copyWith({
    Object? style = $absent,
    Object? centerTitle = $absent,
    Object? statusBarShadow = $absent,
    Object? elevation = $absent,
    Object? scrolledUnderElevation = $absent,
  }) {
    final $self = this as M2AppBarThemeData;
    return M2AppBarThemeData(
      style: identical(style, $absent) ? $self.style : style as Style?,
      centerTitle: identical(centerTitle, $absent) ? $self.centerTitle : centerTitle as bool?,
      statusBarShadow: identical(statusBarShadow, $absent) ? $self.statusBarShadow : statusBarShadow as bool?,
      elevation: identical(elevation, $absent) ? $self.elevation : (elevation as num?)?.toDouble(),
      scrolledUnderElevation: identical(scrolledUnderElevation, $absent)
          ? $self.scrolledUnderElevation
          : (scrolledUnderElevation as num?)?.toDouble(),
    );
  }

  @override
  M2AppBarThemeData merge(M2AppBarThemeData? other) {
    final $self = this as M2AppBarThemeData;
    if (other == null) return $self;
    final $style = other.style;

    return M2AppBarThemeData(
      style: $self.style == null ? $style : ($style == null ? $self.style : $self.style!.merge($style)),
      centerTitle: other.centerTitle ?? $self.centerTitle,
      statusBarShadow: other.statusBarShadow ?? $self.statusBarShadow,
      elevation: other.elevation ?? $self.elevation,
      scrolledUnderElevation: other.scrolledUnderElevation ?? $self.scrolledUnderElevation,
    );
  }
}
