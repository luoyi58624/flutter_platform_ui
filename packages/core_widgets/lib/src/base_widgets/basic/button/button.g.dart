// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'button.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$ButtonThemeData implements ElMergeModel<ButtonThemeData> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ButtonThemeData || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ButtonThemeData;
    return $self.minWidth == other.minWidth &&
        $self.minHeight == other.minHeight &&
        $self.blockMinHeight == other.blockMinHeight &&
        $self.rounded == other.rounded &&
        $self.fontSize == other.fontSize &&
        $self.fontWeight == other.fontWeight &&
        $self.iconSize == other.iconSize &&
        $self.bgColor == other.bgColor &&
        $self.borderWidth == other.borderWidth &&
        $self.borderColor == other.borderColor &&
        $self.padding == other.padding;
  }

  @override
  int get hashCode {
    final $self = this as ButtonThemeData;
    return Object.hash(
      runtimeType,
      $self.minWidth.hashCode,
      $self.minHeight.hashCode,
      $self.blockMinHeight.hashCode,
      $self.rounded.hashCode,
      $self.fontSize.hashCode,
      $self.fontWeight.hashCode,
      $self.iconSize.hashCode,
      $self.bgColor.hashCode,
      $self.borderWidth.hashCode,
      $self.borderColor.hashCode,
      $self.padding.hashCode,
    );
  }

  ButtonThemeData copyWith({
    Object? minWidth = $absent,
    Object? minHeight = $absent,
    Object? blockMinHeight = $absent,
    Object? rounded = $absent,
    Object? fontSize = $absent,
    Object? fontWeight = $absent,
    Object? iconSize = $absent,
    Object? bgColor = $absent,
    Object? borderWidth = $absent,
    Object? borderColor = $absent,
    Object? padding = $absent,
  }) {
    final $self = this as ButtonThemeData;
    return ButtonThemeData(
      minWidth: identical(minWidth, $absent)
          ? $self.minWidth
          : (minWidth as num?)?.toDouble(),
      minHeight: identical(minHeight, $absent)
          ? $self.minHeight
          : (minHeight as num?)?.toDouble(),
      blockMinHeight: identical(blockMinHeight, $absent)
          ? $self.blockMinHeight
          : (blockMinHeight as num?)?.toDouble(),
      rounded: identical(rounded, $absent)
          ? $self.rounded
          : (rounded as num?)?.toDouble(),
      fontSize: identical(fontSize, $absent)
          ? $self.fontSize
          : (fontSize as num?)?.toDouble(),
      fontWeight: identical(fontWeight, $absent)
          ? $self.fontWeight
          : fontWeight as FontWeight?,
      iconSize: identical(iconSize, $absent)
          ? $self.iconSize
          : (iconSize as num?)?.toDouble(),
      bgColor: identical(bgColor, $absent) ? $self.bgColor : bgColor as Color?,
      borderWidth: identical(borderWidth, $absent)
          ? $self.borderWidth
          : (borderWidth as num?)?.toDouble(),
      borderColor: identical(borderColor, $absent)
          ? $self.borderColor
          : borderColor as Color?,
      padding: identical(padding, $absent)
          ? $self.padding
          : padding as EdgeInsets?,
    );
  }

  @override
  ButtonThemeData merge(ButtonThemeData? other) {
    final $self = this as ButtonThemeData;
    if (other == null) return $self;

    return ButtonThemeData(
      minWidth: other.minWidth ?? $self.minWidth,
      minHeight: other.minHeight ?? $self.minHeight,
      blockMinHeight: other.blockMinHeight ?? $self.blockMinHeight,
      rounded: other.rounded ?? $self.rounded,
      fontSize: other.fontSize ?? $self.fontSize,
      fontWeight: other.fontWeight ?? $self.fontWeight,
      iconSize: other.iconSize ?? $self.iconSize,
      bgColor: other.bgColor ?? $self.bgColor,
      borderWidth: other.borderWidth ?? $self.borderWidth,
      borderColor: other.borderColor ?? $self.borderColor,
      padding: other.padding ?? $self.padding,
    );
  }
}
