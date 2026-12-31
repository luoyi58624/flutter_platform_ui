// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resolved.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$ResolvedStyle {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ResolvedStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ResolvedStyle;
    return $self.textStyle == other.textStyle &&
        $self.local == other.local &&
        $self.textAlign == other.textAlign &&
        $self.softWrap == other.softWrap &&
        $self.textOverflow == other.textOverflow &&
        $self.maxLines == other.maxLines &&
        $self.textDecorationLine == other.textDecorationLine &&
        $self.textBackgroundColor == other.textBackgroundColor &&
        $self.inheritedBox == other.inheritedBox &&
        $self.box == other.box &&
        $self.inheritedVars == other.inheritedVars;
  }

  @override
  int get hashCode {
    final $self = this as ResolvedStyle;
    return Object.hash(
      runtimeType,
      $self.textStyle.hashCode,
      $self.local.hashCode,
      $self.textAlign.hashCode,
      $self.softWrap.hashCode,
      $self.textOverflow.hashCode,
      $self.maxLines.hashCode,
      $self.textDecorationLine.hashCode,
      $self.textBackgroundColor.hashCode,
      $self.inheritedBox.hashCode,
      $self.box.hashCode,
      $self.inheritedVars.hashCode,
    );
  }

  ResolvedStyle copyWith({
    Object? textStyle = $absent,
    Object? local = $absent,
    Object? textAlign = $absent,
    Object? softWrap = $absent,
    Object? textOverflow = $absent,
    Object? maxLines = $absent,
    Object? textDecorationLine = $absent,
    Object? textBackgroundColor = $absent,
    Object? inheritedBox = $absent,
    Object? box = $absent,
    Object? inheritedVars = $absent,
  }) {
    final $self = this as ResolvedStyle;
    return ResolvedStyle(
      textStyle: identical(textStyle, $absent) ? $self.textStyle : textStyle! as TextStyle,
      local: identical(local, $absent)
          ? $self.local
          : local
                as ({
                  StyleOptions? options,
                  Color? selectionBackgroundColor,
                  Color? selectionColor,
                  TextOptions? textOptions,
                  UserSelect? userSelect,
                })?,
      textAlign: identical(textAlign, $absent) ? $self.textAlign : textAlign as TextAlign?,
      softWrap: identical(softWrap, $absent) ? $self.softWrap : softWrap as bool?,
      textOverflow: identical(textOverflow, $absent) ? $self.textOverflow : textOverflow as TextOverflow?,
      maxLines: identical(maxLines, $absent) ? $self.maxLines : maxLines as int?,
      textDecorationLine: identical(textDecorationLine, $absent)
          ? $self.textDecorationLine
          : textDecorationLine as TextDecoration?,
      textBackgroundColor: identical(textBackgroundColor, $absent)
          ? $self.textBackgroundColor
          : textBackgroundColor as Color?,
      inheritedBox: identical(inheritedBox, $absent) ? $self.inheritedBox : inheritedBox! as InheritedBox,
      box: identical(box, $absent) ? $self.box : box! as ResolvedBox,
      inheritedVars: identical(inheritedVars, $absent) ? $self.inheritedVars : inheritedVars! as InheritedVars,
    );
  }
}

mixin _$InheritedBox {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! InheritedBox || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as InheritedBox;
    return $self.direction == other.direction &&
        $self.cursor == other.cursor &&
        $self.pointerEvents == other.pointerEvents &&
        $self.iconSize == other.iconSize &&
        $self.iconColor == other.iconColor;
  }

  @override
  int get hashCode {
    final $self = this as InheritedBox;
    return Object.hash(
      runtimeType,
      $self.direction.hashCode,
      $self.cursor.hashCode,
      $self.pointerEvents.hashCode,
      $self.iconSize.hashCode,
      $self.iconColor.hashCode,
    );
  }
}

mixin _$ResolvedBox {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ResolvedBox || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ResolvedBox;
    return $self.width == other.width &&
        $self.height == other.height &&
        $self.widthFactor == other.widthFactor &&
        $self.heightFactor == other.heightFactor &&
        $self.bgColor == other.bgColor &&
        $self.padding == other.padding &&
        $self.margin == other.margin &&
        $self.alignment == other.alignment &&
        $self.border == other.border &&
        $self.borderRadius == other.borderRadius &&
        $self.clipPath == other.clipPath &&
        $ElGenUtil.valueEquals($self.boxShadow, other.boxShadow) &&
        $self.minWidth == other.minWidth &&
        $self.maxWidth == other.maxWidth &&
        $self.minHeight == other.minHeight &&
        $self.maxHeight == other.maxHeight &&
        $self.opacity == other.opacity &&
        $self.transform == other.transform &&
        $self.transformOrigin == other.transformOrigin &&
        $self.clipBehavior == other.clipBehavior &&
        $self.gradient == other.gradient &&
        $self.backgroundImage == other.backgroundImage &&
        $self.outline == other.outline &&
        $self.aspectRatio == other.aspectRatio &&
        $self.filter == other.filter &&
        $self.backdropFilter == other.backdropFilter;
  }

  @override
  int get hashCode {
    final $self = this as ResolvedBox;
    return Object.hashAll([
      runtimeType,
      $self.width.hashCode,
      $self.height.hashCode,
      $self.widthFactor.hashCode,
      $self.heightFactor.hashCode,
      $self.bgColor.hashCode,
      $self.padding.hashCode,
      $self.margin.hashCode,
      $self.alignment.hashCode,
      $self.border.hashCode,
      $self.borderRadius.hashCode,
      $self.clipPath.hashCode,
      $ElGenUtil.valueHash($self.boxShadow),
      $self.minWidth.hashCode,
      $self.maxWidth.hashCode,
      $self.minHeight.hashCode,
      $self.maxHeight.hashCode,
      $self.opacity.hashCode,
      $self.transform.hashCode,
      $self.transformOrigin.hashCode,
      $self.clipBehavior.hashCode,
      $self.gradient.hashCode,
      $self.backgroundImage.hashCode,
      $self.outline.hashCode,
      $self.aspectRatio.hashCode,
      $self.filter.hashCode,
      $self.backdropFilter.hashCode,
    ]);
  }
}
