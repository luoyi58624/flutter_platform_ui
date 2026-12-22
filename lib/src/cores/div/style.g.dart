// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'style.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$ElStyle implements ElMergeModel<ElStyle> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ElStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ElStyle;
    return $ElGenUtil.typedMapEquals($self.vars, other.vars) &&
        $self.textOptions == other.textOptions &&
        $self.color == other.color &&
        $self.fontSize == other.fontSize &&
        $self.fontWeight == other.fontWeight &&
        $self.fontStyle == other.fontStyle &&
        $self.fontFamily == other.fontFamily &&
        $ElGenUtil.valueEquals(
          $self.fontFamilyFallback,
          other.fontFamilyFallback,
        ) &&
        $self.lineHeight == other.lineHeight &&
        $self.letterSpacing == other.letterSpacing &&
        $self.wordSpacing == other.wordSpacing &&
        $ElGenUtil.valueEquals(
          $self.fontFeatureSettings,
          other.fontFeatureSettings,
        ) &&
        $self.textAlign == other.textAlign &&
        $ElGenUtil.valueEquals($self.textShadow, other.textShadow) &&
        $self.textGradient == other.textGradient &&
        $self.textDecorationLine == other.textDecorationLine &&
        $self.textDecorationColor == other.textDecorationColor &&
        $self.textDecorationStyle == other.textDecorationStyle &&
        $self.textDecorationThickness == other.textDecorationThickness &&
        $self.textBackgroundColor == other.textBackgroundColor &&
        $ElGenUtil.valueEquals(
          $self.fontVariationSettings,
          other.fontVariationSettings,
        ) &&
        $self.softWrap == other.softWrap &&
        $self.textOverflow == other.textOverflow &&
        $self.maxLines == other.maxLines &&
        $self.direction == other.direction &&
        $self.cursor == other.cursor &&
        $self.pointerEvents == other.pointerEvents &&
        $self.iconSize == other.iconSize &&
        $self.iconColor == other.iconColor &&
        $self.userSelect == other.userSelect &&
        $ElGenUtil.valueEquals($self.width, other.width) &&
        $ElGenUtil.valueEquals($self.height, other.height) &&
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
        $ElGenUtil.valueEquals($self.minWidth, other.minWidth) &&
        $ElGenUtil.valueEquals($self.maxWidth, other.maxWidth) &&
        $ElGenUtil.valueEquals($self.minHeight, other.minHeight) &&
        $ElGenUtil.valueEquals($self.maxHeight, other.maxHeight) &&
        $self.opacity == other.opacity &&
        $self.transform == other.transform &&
        $self.transformOrigin == other.transformOrigin &&
        $self.clipBehavior == other.clipBehavior &&
        $self.gradient == other.gradient &&
        $self.backgroundImage == other.backgroundImage &&
        $self.outline == other.outline &&
        $self.aspectRatio == other.aspectRatio &&
        $self.filter == other.filter &&
        $self.backdropFilter == other.backdropFilter &&
        $self.xs == other.xs &&
        $self.sm == other.sm &&
        $self.md == other.md &&
        $self.lg == other.lg &&
        $self.xl == other.xl &&
        $self.hovered == other.hovered &&
        $self.pressed == other.pressed &&
        $self.focused == other.focused &&
        $self.focusVisible == other.focusVisible &&
        $self.focusWithin == other.focusWithin &&
        $self.selected == other.selected &&
        $self.disabled == other.disabled &&
        $self.selection == other.selection &&
        $self.dark == other.dark &&
        $ElGenUtil.valueEquals($self.transition, other.transition) &&
        $ElGenUtil.valueEquals($self.animation, other.animation) &&
        $self.starting == other.starting;
  }

  @override
  int get hashCode {
    final $self = this as ElStyle;
    return Object.hashAll([
      runtimeType,
      $ElGenUtil.typedMapHash($self.vars),
      $self.textOptions.hashCode,
      $self.color.hashCode,
      $self.fontSize.hashCode,
      $self.fontWeight.hashCode,
      $self.fontStyle.hashCode,
      $self.fontFamily.hashCode,
      $ElGenUtil.valueHash($self.fontFamilyFallback),
      $self.lineHeight.hashCode,
      $self.letterSpacing.hashCode,
      $self.wordSpacing.hashCode,
      $ElGenUtil.valueHash($self.fontFeatureSettings),
      $self.textAlign.hashCode,
      $ElGenUtil.valueHash($self.textShadow),
      $self.textGradient.hashCode,
      $self.textDecorationLine.hashCode,
      $self.textDecorationColor.hashCode,
      $self.textDecorationStyle.hashCode,
      $self.textDecorationThickness.hashCode,
      $self.textBackgroundColor.hashCode,
      $ElGenUtil.valueHash($self.fontVariationSettings),
      $self.softWrap.hashCode,
      $self.textOverflow.hashCode,
      $self.maxLines.hashCode,
      $self.direction.hashCode,
      $self.cursor.hashCode,
      $self.pointerEvents.hashCode,
      $self.iconSize.hashCode,
      $self.iconColor.hashCode,
      $self.userSelect.hashCode,
      $ElGenUtil.valueHash($self.width),
      $ElGenUtil.valueHash($self.height),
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
      $ElGenUtil.valueHash($self.minWidth),
      $ElGenUtil.valueHash($self.maxWidth),
      $ElGenUtil.valueHash($self.minHeight),
      $ElGenUtil.valueHash($self.maxHeight),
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
      $self.xs.hashCode,
      $self.sm.hashCode,
      $self.md.hashCode,
      $self.lg.hashCode,
      $self.xl.hashCode,
      $self.hovered.hashCode,
      $self.pressed.hashCode,
      $self.focused.hashCode,
      $self.focusVisible.hashCode,
      $self.focusWithin.hashCode,
      $self.selected.hashCode,
      $self.disabled.hashCode,
      $self.selection.hashCode,
      $self.dark.hashCode,
      $ElGenUtil.valueHash($self.transition),
      $ElGenUtil.valueHash($self.animation),
      $self.starting.hashCode,
    ]);
  }

  ElStyle copyWith({
    Object? vars = $absent,
    Object? textOptions = $absent,
    Object? color = $absent,
    Object? fontSize = $absent,
    Object? fontWeight = $absent,
    Object? fontStyle = $absent,
    Object? fontFamily = $absent,
    Object? fontFamilyFallback = $absent,
    Object? lineHeight = $absent,
    Object? letterSpacing = $absent,
    Object? wordSpacing = $absent,
    Object? fontFeatureSettings = $absent,
    Object? textAlign = $absent,
    Object? textShadow = $absent,
    Object? textGradient = $absent,
    Object? textDecorationLine = $absent,
    Object? textDecorationColor = $absent,
    Object? textDecorationStyle = $absent,
    Object? textDecorationThickness = $absent,
    Object? textBackgroundColor = $absent,
    Object? fontVariationSettings = $absent,
    Object? softWrap = $absent,
    Object? textOverflow = $absent,
    Object? maxLines = $absent,
    Object? direction = $absent,
    Object? cursor = $absent,
    Object? pointerEvents = $absent,
    Object? iconSize = $absent,
    Object? iconColor = $absent,
    Object? userSelect = $absent,
    Object? width = $absent,
    Object? height = $absent,
    Object? widthFactor = $absent,
    Object? heightFactor = $absent,
    Object? bgColor = $absent,
    Object? padding = $absent,
    Object? margin = $absent,
    Object? alignment = $absent,
    Object? border = $absent,
    Object? borderRadius = $absent,
    Object? clipPath = $absent,
    Object? boxShadow = $absent,
    Object? minWidth = $absent,
    Object? maxWidth = $absent,
    Object? minHeight = $absent,
    Object? maxHeight = $absent,
    Object? opacity = $absent,
    Object? transform = $absent,
    Object? transformOrigin = $absent,
    Object? clipBehavior = $absent,
    Object? gradient = $absent,
    Object? backgroundImage = $absent,
    Object? outline = $absent,
    Object? aspectRatio = $absent,
    Object? filter = $absent,
    Object? backdropFilter = $absent,
    Object? xs = $absent,
    Object? sm = $absent,
    Object? md = $absent,
    Object? lg = $absent,
    Object? xl = $absent,
    Object? hovered = $absent,
    Object? pressed = $absent,
    Object? focused = $absent,
    Object? focusVisible = $absent,
    Object? focusWithin = $absent,
    Object? selected = $absent,
    Object? disabled = $absent,
    Object? selection = $absent,
    Object? dark = $absent,
    Object? transition = $absent,
    Object? animation = $absent,
    Object? starting = $absent,
  }) {
    final $self = this as ElStyle;
    return ElStyle(
      vars: identical(vars, $absent)
          ? $self.vars
          : vars as Map<Object, Object>?,
      textOptions: identical(textOptions, $absent)
          ? $self.textOptions
          : textOptions as ElTextOptions?,
      color: identical(color, $absent) ? $self.color : color as Color?,
      fontSize: identical(fontSize, $absent)
          ? $self.fontSize
          : (fontSize as num?)?.toDouble(),
      fontWeight: identical(fontWeight, $absent)
          ? $self.fontWeight
          : fontWeight as FontWeight?,
      fontStyle: identical(fontStyle, $absent)
          ? $self.fontStyle
          : fontStyle as FontStyle?,
      fontFamily: identical(fontFamily, $absent)
          ? $self.fontFamily
          : fontFamily as String?,
      fontFamilyFallback: identical(fontFamilyFallback, $absent)
          ? $self.fontFamilyFallback
          : fontFamilyFallback as List<String>?,
      lineHeight: identical(lineHeight, $absent)
          ? $self.lineHeight
          : (lineHeight as num?)?.toDouble(),
      letterSpacing: identical(letterSpacing, $absent)
          ? $self.letterSpacing
          : (letterSpacing as num?)?.toDouble(),
      wordSpacing: identical(wordSpacing, $absent)
          ? $self.wordSpacing
          : (wordSpacing as num?)?.toDouble(),
      fontFeatureSettings: identical(fontFeatureSettings, $absent)
          ? $self.fontFeatureSettings
          : fontFeatureSettings as List<FontFeature>?,
      textAlign: identical(textAlign, $absent)
          ? $self.textAlign
          : textAlign as TextAlign?,
      textShadow: identical(textShadow, $absent)
          ? $self.textShadow
          : textShadow as List<Shadow>?,
      textGradient: identical(textGradient, $absent)
          ? $self.textGradient
          : textGradient as Gradient?,
      textDecorationLine: identical(textDecorationLine, $absent)
          ? $self.textDecorationLine
          : textDecorationLine as TextDecoration?,
      textDecorationColor: identical(textDecorationColor, $absent)
          ? $self.textDecorationColor
          : textDecorationColor as Color?,
      textDecorationStyle: identical(textDecorationStyle, $absent)
          ? $self.textDecorationStyle
          : textDecorationStyle as TextDecorationStyle?,
      textDecorationThickness: identical(textDecorationThickness, $absent)
          ? $self.textDecorationThickness
          : (textDecorationThickness as num?)?.toDouble(),
      textBackgroundColor: identical(textBackgroundColor, $absent)
          ? $self.textBackgroundColor
          : textBackgroundColor as Color?,
      fontVariationSettings: identical(fontVariationSettings, $absent)
          ? $self.fontVariationSettings
          : fontVariationSettings as List<FontVariation>?,
      softWrap: identical(softWrap, $absent)
          ? $self.softWrap
          : softWrap as bool?,
      textOverflow: identical(textOverflow, $absent)
          ? $self.textOverflow
          : textOverflow as TextOverflow?,
      maxLines: identical(maxLines, $absent)
          ? $self.maxLines
          : maxLines as int?,
      direction: identical(direction, $absent)
          ? $self.direction
          : direction as TextDirection?,
      cursor: identical(cursor, $absent)
          ? $self.cursor
          : cursor as MouseCursor?,
      pointerEvents: identical(pointerEvents, $absent)
          ? $self.pointerEvents
          : pointerEvents as ElPointerEvents?,
      iconSize: identical(iconSize, $absent)
          ? $self.iconSize
          : (iconSize as num?)?.toDouble(),
      iconColor: identical(iconColor, $absent)
          ? $self.iconColor
          : iconColor as Color?,
      userSelect: identical(userSelect, $absent)
          ? $self.userSelect
          : userSelect as ElUserSelect?,
      width: identical(width, $absent) ? $self.width : width,
      height: identical(height, $absent) ? $self.height : height,
      widthFactor: identical(widthFactor, $absent)
          ? $self.widthFactor
          : (widthFactor as num?)?.toDouble(),
      heightFactor: identical(heightFactor, $absent)
          ? $self.heightFactor
          : (heightFactor as num?)?.toDouble(),
      bgColor: identical(bgColor, $absent) ? $self.bgColor : bgColor as Color?,
      padding: identical(padding, $absent)
          ? $self.padding
          : padding as EdgeInsetsGeometry?,
      margin: identical(margin, $absent)
          ? $self.margin
          : margin as EdgeInsetsGeometry?,
      alignment: identical(alignment, $absent)
          ? $self.alignment
          : alignment as AlignmentGeometry?,
      border: identical(border, $absent) ? $self.border : border as ElBorder?,
      borderRadius: identical(borderRadius, $absent)
          ? $self.borderRadius
          : borderRadius as BorderRadiusGeometry?,
      clipPath: identical(clipPath, $absent)
          ? $self.clipPath
          : clipPath as CustomClipper<Path>?,
      boxShadow: identical(boxShadow, $absent)
          ? $self.boxShadow
          : boxShadow as List<BoxShadow>?,
      minWidth: identical(minWidth, $absent) ? $self.minWidth : minWidth,
      maxWidth: identical(maxWidth, $absent) ? $self.maxWidth : maxWidth,
      minHeight: identical(minHeight, $absent) ? $self.minHeight : minHeight,
      maxHeight: identical(maxHeight, $absent) ? $self.maxHeight : maxHeight,
      opacity: identical(opacity, $absent)
          ? $self.opacity
          : (opacity as num?)?.toDouble(),
      transform: identical(transform, $absent)
          ? $self.transform
          : transform as ElTransform?,
      transformOrigin: identical(transformOrigin, $absent)
          ? $self.transformOrigin
          : transformOrigin as AlignmentGeometry?,
      clipBehavior: identical(clipBehavior, $absent)
          ? $self.clipBehavior
          : clipBehavior as Clip?,
      gradient: identical(gradient, $absent)
          ? $self.gradient
          : gradient as Gradient?,
      backgroundImage: identical(backgroundImage, $absent)
          ? $self.backgroundImage
          : backgroundImage as DecorationImage?,
      outline: identical(outline, $absent)
          ? $self.outline
          : outline as ElOutline?,
      aspectRatio: identical(aspectRatio, $absent)
          ? $self.aspectRatio
          : (aspectRatio as num?)?.toDouble(),
      filter: identical(filter, $absent) ? $self.filter : filter as ElFilter?,
      backdropFilter: identical(backdropFilter, $absent)
          ? $self.backdropFilter
          : backdropFilter as ElFilter?,
      xs: identical(xs, $absent) ? $self.xs : xs as ElStyle?,
      sm: identical(sm, $absent) ? $self.sm : sm as ElStyle?,
      md: identical(md, $absent) ? $self.md : md as ElStyle?,
      lg: identical(lg, $absent) ? $self.lg : lg as ElStyle?,
      xl: identical(xl, $absent) ? $self.xl : xl as ElStyle?,
      hovered: identical(hovered, $absent)
          ? $self.hovered
          : hovered as ElStyle?,
      pressed: identical(pressed, $absent)
          ? $self.pressed
          : pressed as ElStyle?,
      focused: identical(focused, $absent)
          ? $self.focused
          : focused as ElStyle?,
      focusVisible: identical(focusVisible, $absent)
          ? $self.focusVisible
          : focusVisible as ElStyle?,
      focusWithin: identical(focusWithin, $absent)
          ? $self.focusWithin
          : focusWithin as ElStyle?,
      selected: identical(selected, $absent)
          ? $self.selected
          : selected as ElStyle?,
      disabled: identical(disabled, $absent)
          ? $self.disabled
          : disabled as ElStyle?,
      selection: identical(selection, $absent)
          ? $self.selection
          : selection as ElStyle?,
      dark: identical(dark, $absent) ? $self.dark : dark as ElStyle?,
      transition: identical(transition, $absent)
          ? $self.transition
          : transition as List<ElTransition>?,
      animation: identical(animation, $absent)
          ? $self.animation
          : animation as List<ElAnimation>?,
      starting: identical(starting, $absent)
          ? $self.starting
          : starting as ElStyle?,
    );
  }

  @override
  ElStyle merge(ElStyle? other) {
    final $self = this as ElStyle;
    if (other == null) return $self;
    final $vars = other.vars;
    final $textOptions = other.textOptions;
    final $xs = other.xs;
    final $sm = other.sm;
    final $md = other.md;
    final $lg = other.lg;
    final $xl = other.xl;
    final $hovered = other.hovered;
    final $pressed = other.pressed;
    final $focused = other.focused;
    final $focusVisible = other.focusVisible;
    final $focusWithin = other.focusWithin;
    final $selected = other.selected;
    final $disabled = other.disabled;
    final $selection = other.selection;
    final $dark = other.dark;
    final $starting = other.starting;

    return ElStyle(
      vars: $self.vars == null
          ? $vars
          : ($vars == null
                ? $self.vars
                : $ElGenUtil.mergeMapValues(
                    $self.vars!,
                    $vars,
                    ElMergeModel.mergeValue,
                  )),
      textOptions: $self.textOptions == null
          ? $textOptions
          : ($textOptions == null
                ? $self.textOptions
                : $self.textOptions!.merge($textOptions)),
      color: other.color ?? $self.color,
      fontSize: other.fontSize ?? $self.fontSize,
      fontWeight: other.fontWeight ?? $self.fontWeight,
      fontStyle: other.fontStyle ?? $self.fontStyle,
      fontFamily: other.fontFamily ?? $self.fontFamily,
      fontFamilyFallback: other.fontFamilyFallback ?? $self.fontFamilyFallback,
      lineHeight: other.lineHeight ?? $self.lineHeight,
      letterSpacing: other.letterSpacing ?? $self.letterSpacing,
      wordSpacing: other.wordSpacing ?? $self.wordSpacing,
      fontFeatureSettings:
          other.fontFeatureSettings ?? $self.fontFeatureSettings,
      textAlign: other.textAlign ?? $self.textAlign,
      textShadow: other.textShadow ?? $self.textShadow,
      textGradient: other.textGradient ?? $self.textGradient,
      textDecorationLine: other.textDecorationLine ?? $self.textDecorationLine,
      textDecorationColor:
          other.textDecorationColor ?? $self.textDecorationColor,
      textDecorationStyle:
          other.textDecorationStyle ?? $self.textDecorationStyle,
      textDecorationThickness:
          other.textDecorationThickness ?? $self.textDecorationThickness,
      textBackgroundColor:
          other.textBackgroundColor ?? $self.textBackgroundColor,
      fontVariationSettings:
          other.fontVariationSettings ?? $self.fontVariationSettings,
      softWrap: other.softWrap ?? $self.softWrap,
      textOverflow: other.textOverflow ?? $self.textOverflow,
      maxLines: other.maxLines ?? $self.maxLines,
      direction: other.direction ?? $self.direction,
      cursor: other.cursor ?? $self.cursor,
      pointerEvents: other.pointerEvents ?? $self.pointerEvents,
      iconSize: other.iconSize ?? $self.iconSize,
      iconColor: other.iconColor ?? $self.iconColor,
      userSelect: other.userSelect ?? $self.userSelect,
      width: other.width ?? $self.width,
      height: other.height ?? $self.height,
      widthFactor: other.widthFactor ?? $self.widthFactor,
      heightFactor: other.heightFactor ?? $self.heightFactor,
      bgColor: other.bgColor ?? $self.bgColor,
      padding: other.padding ?? $self.padding,
      margin: other.margin ?? $self.margin,
      alignment: other.alignment ?? $self.alignment,
      border: other.border ?? $self.border,
      borderRadius: other.borderRadius ?? $self.borderRadius,
      clipPath: other.clipPath ?? $self.clipPath,
      boxShadow: other.boxShadow ?? $self.boxShadow,
      minWidth: other.minWidth ?? $self.minWidth,
      maxWidth: other.maxWidth ?? $self.maxWidth,
      minHeight: other.minHeight ?? $self.minHeight,
      maxHeight: other.maxHeight ?? $self.maxHeight,
      opacity: other.opacity ?? $self.opacity,
      transform: other.transform ?? $self.transform,
      transformOrigin: other.transformOrigin ?? $self.transformOrigin,
      clipBehavior: other.clipBehavior ?? $self.clipBehavior,
      gradient: other.gradient ?? $self.gradient,
      backgroundImage: other.backgroundImage ?? $self.backgroundImage,
      outline: other.outline ?? $self.outline,
      aspectRatio: other.aspectRatio ?? $self.aspectRatio,
      filter: other.filter ?? $self.filter,
      backdropFilter: other.backdropFilter ?? $self.backdropFilter,
      xs: $self.xs == null
          ? $xs
          : ($xs == null ? $self.xs : $self.xs!.merge($xs)),
      sm: $self.sm == null
          ? $sm
          : ($sm == null ? $self.sm : $self.sm!.merge($sm)),
      md: $self.md == null
          ? $md
          : ($md == null ? $self.md : $self.md!.merge($md)),
      lg: $self.lg == null
          ? $lg
          : ($lg == null ? $self.lg : $self.lg!.merge($lg)),
      xl: $self.xl == null
          ? $xl
          : ($xl == null ? $self.xl : $self.xl!.merge($xl)),
      hovered: $self.hovered == null
          ? $hovered
          : ($hovered == null ? $self.hovered : $self.hovered!.merge($hovered)),
      pressed: $self.pressed == null
          ? $pressed
          : ($pressed == null ? $self.pressed : $self.pressed!.merge($pressed)),
      focused: $self.focused == null
          ? $focused
          : ($focused == null ? $self.focused : $self.focused!.merge($focused)),
      focusVisible: $self.focusVisible == null
          ? $focusVisible
          : ($focusVisible == null
                ? $self.focusVisible
                : $self.focusVisible!.merge($focusVisible)),
      focusWithin: $self.focusWithin == null
          ? $focusWithin
          : ($focusWithin == null
                ? $self.focusWithin
                : $self.focusWithin!.merge($focusWithin)),
      selected: $self.selected == null
          ? $selected
          : ($selected == null
                ? $self.selected
                : $self.selected!.merge($selected)),
      disabled: $self.disabled == null
          ? $disabled
          : ($disabled == null
                ? $self.disabled
                : $self.disabled!.merge($disabled)),
      selection: $self.selection == null
          ? $selection
          : ($selection == null
                ? $self.selection
                : $self.selection!.merge($selection)),
      dark: $self.dark == null
          ? $dark
          : ($dark == null ? $self.dark : $self.dark!.merge($dark)),
      transition: other.transition ?? $self.transition,
      animation: other.animation ?? $self.animation,
      starting: $self.starting == null
          ? $starting
          : ($starting == null
                ? $self.starting
                : $self.starting!.merge($starting)),
    );
  }
}

mixin _$ElTextOptions {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! ElTextOptions || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as ElTextOptions;
    return $self.locale == other.locale &&
        $self.textScaler == other.textScaler &&
        $self.strutStyle == other.strutStyle &&
        $self.textWidthBasis == other.textWidthBasis &&
        $self.textHeightBehavior == other.textHeightBehavior &&
        $self.leadingDistribution == other.leadingDistribution &&
        $self.textBaseline == other.textBaseline;
  }

  @override
  int get hashCode {
    final $self = this as ElTextOptions;
    return Object.hash(
      runtimeType,
      $self.locale.hashCode,
      $self.textScaler.hashCode,
      $self.strutStyle.hashCode,
      $self.textWidthBasis.hashCode,
      $self.textHeightBehavior.hashCode,
      $self.leadingDistribution.hashCode,
      $self.textBaseline.hashCode,
    );
  }

  ElTextOptions copyWith({
    Object? locale = $absent,
    Object? textScaler = $absent,
    Object? strutStyle = $absent,
    Object? textWidthBasis = $absent,
    Object? textHeightBehavior = $absent,
    Object? leadingDistribution = $absent,
    Object? textBaseline = $absent,
  }) {
    final $self = this as ElTextOptions;
    return ElTextOptions(
      locale: identical(locale, $absent) ? $self.locale : locale as Locale?,
      textScaler: identical(textScaler, $absent)
          ? $self.textScaler
          : textScaler as TextScaler?,
      strutStyle: identical(strutStyle, $absent)
          ? $self.strutStyle
          : strutStyle as StrutStyle?,
      textWidthBasis: identical(textWidthBasis, $absent)
          ? $self.textWidthBasis
          : textWidthBasis as TextWidthBasis?,
      textHeightBehavior: identical(textHeightBehavior, $absent)
          ? $self.textHeightBehavior
          : textHeightBehavior as TextHeightBehavior?,
      leadingDistribution: identical(leadingDistribution, $absent)
          ? $self.leadingDistribution
          : leadingDistribution as TextLeadingDistribution?,
      textBaseline: identical(textBaseline, $absent)
          ? $self.textBaseline
          : textBaseline as TextBaseline?,
    );
  }
}
