// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'button.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$M2ButtonThemeData implements ElMergeModel<M2ButtonThemeData> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! M2ButtonThemeData || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as M2ButtonThemeData;
    return $self.height == other.height &&
        $self.blockHeight == other.blockHeight &&
        $self.rounded == other.rounded &&
        $self.fontSize == other.fontSize &&
        $self.iconSize == other.iconSize &&
        $self.borderWidth == other.borderWidth &&
        $self.borderColor == other.borderColor &&
        $self.bgColorScale == other.bgColorScale &&
        $self.disabledBgColorScale == other.disabledBgColorScale &&
        $self.disabledColorScale == other.disabledColorScale;
  }

  @override
  int get hashCode {
    final $self = this as M2ButtonThemeData;
    return Object.hash(
      runtimeType,
      $self.height.hashCode,
      $self.blockHeight.hashCode,
      $self.rounded.hashCode,
      $self.fontSize.hashCode,
      $self.iconSize.hashCode,
      $self.borderWidth.hashCode,
      $self.borderColor.hashCode,
      $self.bgColorScale.hashCode,
      $self.disabledBgColorScale.hashCode,
      $self.disabledColorScale.hashCode,
    );
  }

  M2ButtonThemeData copyWith({
    Object? height = $absent,
    Object? blockHeight = $absent,
    Object? rounded = $absent,
    Object? fontSize = $absent,
    Object? iconSize = $absent,
    Object? borderWidth = $absent,
    Object? borderColor = $absent,
    Object? bgColorScale = $absent,
    Object? disabledBgColorScale = $absent,
    Object? disabledColorScale = $absent,
  }) {
    final $self = this as M2ButtonThemeData;
    return M2ButtonThemeData(
      height: identical(height, $absent) ? $self.height : (height as num?)?.toDouble(),
      blockHeight: identical(blockHeight, $absent) ? $self.blockHeight : (blockHeight as num?)?.toDouble(),
      rounded: identical(rounded, $absent) ? $self.rounded : (rounded as num?)?.toDouble(),
      fontSize: identical(fontSize, $absent) ? $self.fontSize : (fontSize as num?)?.toDouble(),
      iconSize: identical(iconSize, $absent) ? $self.iconSize : (iconSize as num?)?.toDouble(),
      borderWidth: identical(borderWidth, $absent) ? $self.borderWidth : (borderWidth as num?)?.toDouble(),
      borderColor: identical(borderColor, $absent) ? $self.borderColor : borderColor as Color?,
      bgColorScale: identical(bgColorScale, $absent) ? $self.bgColorScale : (bgColorScale as num?)?.toDouble(),
      disabledBgColorScale: identical(disabledBgColorScale, $absent)
          ? $self.disabledBgColorScale
          : (disabledBgColorScale as num?)?.toDouble(),
      disabledColorScale: identical(disabledColorScale, $absent)
          ? $self.disabledColorScale
          : (disabledColorScale as num?)?.toDouble(),
    );
  }

  @override
  M2ButtonThemeData merge(M2ButtonThemeData? other) {
    final $self = this as M2ButtonThemeData;
    if (other == null) return $self;

    return M2ButtonThemeData(
      height: other.height ?? $self.height,
      blockHeight: other.blockHeight ?? $self.blockHeight,
      rounded: other.rounded ?? $self.rounded,
      fontSize: other.fontSize ?? $self.fontSize,
      iconSize: other.iconSize ?? $self.iconSize,
      borderWidth: other.borderWidth ?? $self.borderWidth,
      borderColor: other.borderColor ?? $self.borderColor,
      bgColorScale: other.bgColorScale ?? $self.bgColorScale,
      disabledBgColorScale: other.disabledBgColorScale ?? $self.disabledBgColorScale,
      disabledColorScale: other.disabledColorScale ?? $self.disabledColorScale,
    );
  }
}
