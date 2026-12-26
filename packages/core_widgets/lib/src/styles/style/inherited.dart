part of 'resolved.dart';

/// 参与级联的常用文本样式。
@ElModelGenerator(generateEquality: true)
@immutable
class InheritedText with _$InheritedText {
  /// 创建实例。
  const InheritedText({
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.fontFamily,
    this.fontFamilyFallback,
    this.lineHeight,
    this.letterSpacing,
    this.wordSpacing,
    this.fontFeatureSettings,
    this.fontVariationSettings,
    this.textAlign,
    this.textShadow,
    this.textGradient,
    this.textDecorationLine,
    this.textDecorationColor,
    this.textDecorationStyle,
    this.textDecorationThickness,
    this.textBackgroundColor,
    this.softWrap,
    this.textOverflow,
    this.maxLines,
  });

  /// 常用文本初值，高级排版默认值由文本引擎消费时补齐。
  static const InheritedText initial = InheritedText(color: Color(0xff000000), fontSize: 15, lineHeight: 1.2);

  /// 从父节点文本组构造子节点的继承起点。
  ///
  /// [InheritedText] 是性能上的 group，不代表组内所有字段都按 CSS 继承。
  /// textDecorationLine / textBackgroundColor / softWrap / textOverflow / maxLines 必须回到
  /// initial；其余字段保留父值。父节点没有声明这些非继承字段时，直接复用父引用，
  /// 保持常见继承路径的 identical 快路径。
  static InheritedText fromInheritedParent(InheritedText? parent) {
    if (parent == null) return initial;
    if (parent._nonInheritedFieldsAreInitial) return parent;
    return InheritedText(
      color: parent.color,
      fontSize: parent.fontSize,
      fontWeight: parent.fontWeight,
      fontStyle: parent.fontStyle,
      fontFamily: parent.fontFamily,
      fontFamilyFallback: parent.fontFamilyFallback,
      lineHeight: parent.lineHeight,
      letterSpacing: parent.letterSpacing,
      wordSpacing: parent.wordSpacing,
      fontFeatureSettings: parent.fontFeatureSettings,
      fontVariationSettings: parent.fontVariationSettings,
      textAlign: parent.textAlign,
      textShadow: parent.textShadow,
      textGradient: parent.textGradient,
      textDecorationColor: parent.textDecorationColor,
      textDecorationStyle: parent.textDecorationStyle,
      textDecorationThickness: parent.textDecorationThickness,
      textDecorationLine: initial.textDecorationLine,
      textBackgroundColor: initial.textBackgroundColor,
      softWrap: initial.softWrap,
      textOverflow: initial.textOverflow,
      maxLines: initial.maxLines,
    );
  }

  bool get _nonInheritedFieldsAreInitial =>
      textDecorationLine == initial.textDecorationLine &&
      textBackgroundColor == initial.textBackgroundColor &&
      softWrap == initial.softWrap &&
      textOverflow == initial.textOverflow &&
      maxLines == initial.maxLines;

  /// 文本色。CSS 继承。
  final Color? color;

  /// 字号。CSS 继承。
  final double? fontSize;

  /// 字重。CSS 继承。保持强类型（`fontWeight: .w500` 点简写依赖类型上下文）。
  final FontWeight? fontWeight;

  /// 字形。CSS 继承。
  final FontStyle? fontStyle;

  /// 字体族。CSS 继承。
  final String? fontFamily;

  /// 字体回退。CSS 继承。
  final List<String>? fontFamilyFallback;

  /// 行高倍数。CSS 继承。
  final double? lineHeight;

  /// 字符间距。CSS 继承。
  final double? letterSpacing;

  /// 单词间距。CSS 继承。
  final double? wordSpacing;

  /// OpenType 字体特性。CSS 继承。
  final List<FontFeature>? fontFeatureSettings;

  /// Variable Font 可变轴值。CSS 继承。
  /// 保留声明值，最终文字样式不额外调整轴值。
  final List<FontVariation>? fontVariationSettings;

  /// 文本对齐。CSS 继承。
  final TextAlign? textAlign;

  /// 文本阴影列表。CSS 继承。
  final List<Shadow>? textShadow;

  /// 文字渐变（CSS `background-clip: text` 等价，一等字段替代 ShaderMask /
  /// foreground 手工方案）。按 color
  /// 族口径继承（rich inline 子段与嵌套 Div 文本延续渐变）。
  final Gradient? textGradient;

  /// 文本装饰。CSS 不继承。
  final TextDecoration? textDecorationLine;

  /// 装饰线颜色。CSS 继承。
  final Color? textDecorationColor;

  /// 装饰线样式。CSS 继承。
  final TextDecorationStyle? textDecorationStyle;

  /// 装饰线粗细。CSS 继承。
  final double? textDecorationThickness;

  /// 文本背景色。CSS 不继承。
  final Color? textBackgroundColor;

  /// 是否允许软换行。CSS 不继承。
  final bool? softWrap;

  /// 文本溢出策略。CSS 不继承。
  final TextOverflow? textOverflow;

  /// 最大行数。CSS 不继承。
  final int? maxLines;
}

/// 非文本继承字段组（5 个字段）：direction / cursor / pointerEvents /
/// iconSize / iconColor。
@ElModelGenerator(generateEquality: true)
@immutable
class InheritedBox with _$InheritedBox {
  /// 创建实例。
  const InheritedBox({this.direction, this.cursor, this.pointerEvents, this.iconSize, this.iconColor});

  /// 全 null 初值（iconSize / iconColor 除外——图标 glyph 有独立默认，
  /// 不回落文本通道）。
  static const InheritedBox initial = InheritedBox(iconSize: 24, iconColor: Color(0xff909399));

  /// 文本方向（LTR / RTL）。CSS 继承。
  final TextDirection? direction;

  /// 鼠标光标。CSS 继承。
  final MouseCursor? cursor;

  /// 指针命中行为（CSS `pointer-events` 子集）。CSS 继承；hitTest 期实时读取，
  /// 无 layout / paint damage（变化所在帧结束后 MouseTracker 重命中即生效）。
  final PointerEvents? pointerEvents;

  /// 图标字号。CSS 继承。
  final double? iconSize;

  /// 图标颜色。CSS 继承。
  final Color? iconColor;
}
