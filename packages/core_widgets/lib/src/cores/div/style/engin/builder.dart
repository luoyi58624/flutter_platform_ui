import 'package:flutter/painting.dart' hide Border;
import 'package:flutter/rendering.dart' show CustomClipper;
import 'package:flutter/services.dart' show MouseCursor;

import '../../../../foundation/benchmark_probe.dart';
import '../../../../styles/style/dimension.dart';
import '../../../../styles/style/resolved.dart';
import '../../../../styles/style/style.dart';
import 'inherited_vars.dart';

/// 合并样式声明或动画采样值。继承字段默认借用父级，局部字段从空值开始。
class ResolvedStyleBuilder {
  /// 和 [ResolvedStyleBuilder.fromParent] 的继承入口保持一致。
  /// 只接受四组默认引用，不把“等值但属于其他树”的对象写进声明缓存。
  static bool inheritsDefaults(ResolvedStyle? parent) =>
      parent == null ||
      (identical(parent.textStyle, ResolvedStyle.initialTextStyle) &&
          parent.textAlign == null &&
          identical(parent.inheritedBox, InheritedBox.initial) &&
          identical(parent.vars, InheritedVars.empty));

  /// [localBox] 只来自当前节点自己的静态声明，不从父快照复制。
  ResolvedStyleBuilder.fromParent(ResolvedStyle? parent, {this.local, ResolvedBox? localBox})
    : _textStyle = parent?.textStyle ?? ResolvedStyle.initialTextStyle,
      textAlign = parent?.textAlign,
      _inheritedBox = parent?.inheritedBox ?? InheritedBox.initial,
      _baseBox = localBox ?? ResolvedBox.initial,
      _vars = parent == null ? .empty : .of(parent.vars);

  /// 创建空白根。
  ResolvedStyleBuilder.empty() : this.fromParent(null);

  /// 更新已有快照时保留本地排版和装饰，包括动画帧未写入的字段。
  ResolvedStyleBuilder.fromExisting(ResolvedStyle existing)
    : _textStyle = existing.textStyle,
      local = existing.local,
      textAlign = existing.textAlign,
      softWrap = existing.softWrap,
      textOverflow = existing.textOverflow,
      maxLines = existing.maxLines,
      textDecorationLine = existing.textDecorationLine,
      textBackgroundColor = existing.textBackgroundColor,
      _inheritedBox = existing.inheritedBox,
      _baseBox = existing.box,
      _vars = .of(existing.vars);

  final TextStyle _textStyle;

  /// 动画和变量补丁保留本节点配置；继承时只带入新的本地值。
  final LocalStyleValues? local;
  // 对齐可继承；其余五项仅在更新已有快照时带入。
  TextAlign? textAlign;
  bool? softWrap;
  TextOverflow? textOverflow;
  int? maxLines;
  TextDecoration? textDecorationLine;
  Color? textBackgroundColor;
  final InheritedBox _inheritedBox;
  final ResolvedBox _baseBox;

  InheritedVars _vars;

  /// 按级联顺序合并当前层变量，无声明时共享已有表。
  void mergeVars(Map<Object, Object>? local) {
    _vars = _vars.merge(local);
  }

  /// 同值合并结果复用旧实例，避免无效向后代传播。
  void stabilizeVars(Map<Object, Object> previous) {
    _vars = _vars.stabilize(.of(previous));
  }

  TextStyleBuffer? _textBuffer;
  InheritedBoxStyleBuffer? _inheritedBoxBuffer;
  BoxStyleBuffer? _boxBuffer;

  /// 各组只在首次写入时创建，未写入的组不复制字段。
  TextStyleBuffer get text => _textBuffer ??= TextStyleBuffer(_textStyle);
  InheritedBoxStyleBuffer get inheritedBox => _inheritedBoxBuffer ??= InheritedBoxStyleBuffer(_inheritedBox);
  BoxStyleBuffer get box => _boxBuffer ??= BoxStyleBuffer(_baseBox);

  /// 产出不可变快照。
  ResolvedStyle build() {
    assert(++BenchmarkProbe.builderBuildCount > 0);
    return ResolvedStyle(
      textStyle: _textBuffer?.build() ?? _textStyle,
      local: local,
      textAlign: textAlign,
      softWrap: softWrap,
      textOverflow: textOverflow,
      maxLines: maxLines != null && maxLines! <= 0 ? null : maxLines,
      textDecorationLine: textDecorationLine,
      textBackgroundColor: textBackgroundColor,
      inheritedBox: _inheritedBoxBuffer?.build() ?? _inheritedBox,
      box: _boxBuffer?.build() ?? _baseBox,
      vars: _vars,
    );
  }
}

/// 批量合并文字字段。以已有值为初始值，写 null 即清空，无需用哨兵区分未赋值。
class TextStyleBuffer {
  TextStyleBuffer(this._base)
    : color = _base.color,
      fontSize = _base.fontSize,
      fontWeight = _base.fontWeight,
      fontStyle = _base.fontStyle,
      fontFamily = _base.fontFamily,
      fontFamilyFallback = _base.fontFamilyFallback,
      height = _base.height,
      letterSpacing = _base.letterSpacing,
      wordSpacing = _base.wordSpacing,
      fontFeatures = _base.fontFeatures,
      fontVariations = _base.fontVariations,
      shadows = _base.shadows,
      decorationColor = _base.decorationColor,
      decorationStyle = _base.decorationStyle,
      decorationThickness = _base.decorationThickness;

  final TextStyle _base;
  Color? color;
  double? fontSize;
  FontWeight? fontWeight;
  FontStyle? fontStyle;
  String? fontFamily;
  List<String>? fontFamilyFallback;
  double? height;
  double? letterSpacing;
  double? wordSpacing;
  List<FontFeature>? fontFeatures;
  List<FontVariation>? fontVariations;
  List<Shadow>? shadows;
  Color? decorationColor;
  TextDecorationStyle? decorationStyle;
  double? decorationThickness;

  /// 只在值实际变化时构造快照，撤销覆盖或写入同值都保留原引用。
  TextStyle build() {
    if (height != null && height! < 0) height = null;
    if (color == _base.color &&
        fontSize == _base.fontSize &&
        fontWeight == _base.fontWeight &&
        fontStyle == _base.fontStyle &&
        fontFamily == _base.fontFamily &&
        fontFamilyFallback == _base.fontFamilyFallback &&
        height == _base.height &&
        letterSpacing == _base.letterSpacing &&
        wordSpacing == _base.wordSpacing &&
        fontFeatures == _base.fontFeatures &&
        fontVariations == _base.fontVariations &&
        shadows == _base.shadows &&
        decorationColor == _base.decorationColor &&
        decorationStyle == _base.decorationStyle &&
        decorationThickness == _base.decorationThickness) {
      return _base;
    }
    return TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      height: height,
      letterSpacing: letterSpacing,
      wordSpacing: wordSpacing,
      fontFeatures: fontFeatures,
      fontVariations: fontVariations,
      shadows: shadows,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThickness: decorationThickness,
      leadingDistribution: _base.leadingDistribution,
    );
  }
}

/// 方向、光标及图标的继承覆盖。
class InheritedBoxStyleBuffer {
  InheritedBoxStyleBuffer([this._base = InheritedBox.initial])
    : direction = _base.direction,
      cursor = _base.cursor,
      pointerEvents = _base.pointerEvents,
      iconSize = _base.iconSize,
      iconColor = _base.iconColor;

  final InheritedBox _base;
  TextDirection? direction;
  MouseCursor? cursor;
  PointerEvents? pointerEvents;
  double? iconSize;
  Color? iconColor;

  /// 只在值实际变化时构造快照，撤销覆盖或写入同值都保留原引用。
  InheritedBox build() {
    if (direction == _base.direction &&
        cursor == _base.cursor &&
        pointerEvents == _base.pointerEvents &&
        iconSize == _base.iconSize &&
        iconColor == _base.iconColor) {
      return _base;
    }
    return InheritedBox(
      direction: direction,
      cursor: cursor,
      pointerEvents: pointerEvents,
      iconSize: iconSize,
      iconColor: iconColor,
    );
  }
}

/// 盒模型仅在当前节点生效，动画更新时以上一帧为起点。
class BoxStyleBuffer {
  BoxStyleBuffer([this._base = ResolvedBox.initial])
    : width = _base.width,
      height = _base.height,
      widthFactor = _base.widthFactor,
      heightFactor = _base.heightFactor,
      bgColor = _base.bgColor,
      padding = _base.padding,
      margin = _base.margin,
      alignment = _base.alignment,
      border = _base.border,
      borderRadius = _base.borderRadius,
      clipPath = _base.clipPath,
      boxShadow = _base.boxShadow,
      minWidth = _base.minWidth,
      maxWidth = _base.maxWidth,
      minHeight = _base.minHeight,
      maxHeight = _base.maxHeight,
      opacity = _base.opacity,
      transform = _base.transform,
      transformOrigin = _base.transformOrigin,
      clipBehavior = _base.clipBehavior,
      gradient = _base.gradient,
      backgroundImage = _base.backgroundImage,
      outline = _base.outline,
      aspectRatio = _base.aspectRatio,
      filter = _base.filter,
      backdropFilter = _base.backdropFilter {
    assert(++BenchmarkProbe.boxBufferCount > 0);
  }

  final ResolvedBox _base;
  Dimension? width;
  Dimension? height;
  double? widthFactor;
  double? heightFactor;
  Color? bgColor;
  EdgeInsetsGeometry? padding;
  EdgeInsetsGeometry? margin;
  AlignmentGeometry? alignment;
  Border? border;
  BorderRadiusGeometry? borderRadius;
  CustomClipper<Path>? clipPath;
  List<BoxShadow>? boxShadow;
  Dimension? minWidth;
  Dimension? maxWidth;
  Dimension? minHeight;
  Dimension? maxHeight;
  double? opacity;
  Transform? transform;
  AlignmentGeometry? transformOrigin;
  Clip? clipBehavior;
  Gradient? gradient;
  DecorationImage? backgroundImage;
  Outline? outline;
  double? aspectRatio;
  Filter? filter;
  Filter? backdropFilter;

  /// 直接投影和多层合并统一在输出时舍弃负尺寸，不影响层间的覆盖顺序。
  static Dimension? validSize(Dimension? value) => value?.isNegative == true ? null : value;

  /// 只在值实际变化时构造快照，撤销覆盖或写入同值都保留原引用。
  ResolvedBox build() {
    width = validSize(width);
    height = validSize(height);
    if (width == _base.width &&
        height == _base.height &&
        widthFactor == _base.widthFactor &&
        heightFactor == _base.heightFactor &&
        bgColor == _base.bgColor &&
        padding == _base.padding &&
        margin == _base.margin &&
        alignment == _base.alignment &&
        border == _base.border &&
        borderRadius == _base.borderRadius &&
        clipPath == _base.clipPath &&
        boxShadow == _base.boxShadow &&
        minWidth == _base.minWidth &&
        maxWidth == _base.maxWidth &&
        minHeight == _base.minHeight &&
        maxHeight == _base.maxHeight &&
        opacity == _base.opacity &&
        transform == _base.transform &&
        transformOrigin == _base.transformOrigin &&
        clipBehavior == _base.clipBehavior &&
        gradient == _base.gradient &&
        backgroundImage == _base.backgroundImage &&
        outline == _base.outline &&
        aspectRatio == _base.aspectRatio &&
        filter == _base.filter &&
        backdropFilter == _base.backdropFilter) {
      return _base;
    }
    return ResolvedBox(
      width: width,
      height: height,
      widthFactor: widthFactor,
      heightFactor: heightFactor,
      bgColor: bgColor,
      padding: padding,
      margin: margin,
      alignment: alignment,
      border: border,
      borderRadius: borderRadius,
      clipPath: clipPath,
      boxShadow: boxShadow,
      minWidth: minWidth,
      maxWidth: maxWidth,
      minHeight: minHeight,
      maxHeight: maxHeight,
      opacity: opacity,
      transform: transform,
      transformOrigin: transformOrigin,
      clipBehavior: clipBehavior,
      gradient: gradient,
      backgroundImage: backgroundImage,
      outline: outline,
      aspectRatio: aspectRatio,
      filter: filter,
      backdropFilter: backdropFilter,
    );
  }
}
