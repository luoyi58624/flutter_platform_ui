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
    return $self.height == other.height &&
        $self.blockHeight == other.blockHeight &&
        $self.rounded == other.rounded &&
        $self.fontSize == other.fontSize &&
        $self.iconSize == other.iconSize &&
        $self.bgColor == other.bgColor &&
        $self.borderWidth == other.borderWidth &&
        $self.borderColor == other.borderColor;
  }

  @override
  int get hashCode {
    final $self = this as ButtonThemeData;
    return Object.hash(
      runtimeType,
      $self.height.hashCode,
      $self.blockHeight.hashCode,
      $self.rounded.hashCode,
      $self.fontSize.hashCode,
      $self.iconSize.hashCode,
      $self.bgColor.hashCode,
      $self.borderWidth.hashCode,
      $self.borderColor.hashCode,
    );
  }

  ButtonThemeData copyWith({
    Object? height = $absent,
    Object? blockHeight = $absent,
    Object? rounded = $absent,
    Object? fontSize = $absent,
    Object? iconSize = $absent,
    Object? bgColor = $absent,
    Object? borderWidth = $absent,
    Object? borderColor = $absent,
  }) {
    final $self = this as ButtonThemeData;
    return ButtonThemeData(
      height: identical(height, $absent)
          ? $self.height
          : (height as num?)?.toDouble(),
      blockHeight: identical(blockHeight, $absent)
          ? $self.blockHeight
          : (blockHeight as num?)?.toDouble(),
      rounded: identical(rounded, $absent)
          ? $self.rounded
          : (rounded as num?)?.toDouble(),
      fontSize: identical(fontSize, $absent)
          ? $self.fontSize
          : (fontSize as num?)?.toDouble(),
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
    );
  }

  @override
  ButtonThemeData merge(ButtonThemeData? other) {
    final $self = this as ButtonThemeData;
    if (other == null) return $self;

    return ButtonThemeData(
      height: other.height ?? $self.height,
      blockHeight: other.blockHeight ?? $self.blockHeight,
      rounded: other.rounded ?? $self.rounded,
      fontSize: other.fontSize ?? $self.fontSize,
      iconSize: other.iconSize ?? $self.iconSize,
      bgColor: other.bgColor ?? $self.bgColor,
      borderWidth: other.borderWidth ?? $self.borderWidth,
      borderColor: other.borderColor ?? $self.borderColor,
    );
  }
}
