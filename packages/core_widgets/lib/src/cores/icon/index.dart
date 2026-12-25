import 'package:flutter/foundation.dart' show internal;

import '../../../flutter_widgets.dart';
import '../div/element/element.dart' show DivElement;
import '../div/icon/engine.dart' show VectorIconData;
import '../div/index.dart' show Div;
import '../div/style/style.dart' show Style, TextOptions;
import '../div/text/icon_span.dart' show FontIconSpan;
import '../div/text/inline.dart' show InlineSpanProvider, SelfScaledWidgetSpan;
import 'loader.dart' show IconLoader;

/// 字体图标、[Icon.iconify] 名称图标或 [Icon.svg] 内联矢量图标。
///
/// 独立图标占用居中的正方形，尺寸和颜色通过 iconSize / iconColor 独立继承。
/// 混排时普通字体图标直接参与文字基线排版，矢量图标与文字中线对齐。
/// 默认不随系统文字缩放。旋转动画可由 `LoadingWidget` 提供。
class Icon extends Div implements InlineSpanProvider {
  /// 绘制字体图标，例如 `Icon(Icons.home)`。传 null 仅保留尺寸。
  const Icon(
    IconData? child, {
    super.key,
    this.size,
    this.color,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.fontWeight,
    this.textDirection,
    this.applyTextScaling = false,
    super.style,
  }) : name = null,
       svgSource = null,
       loader = null,
       placeholder = null,
       error = null,
       matchTextDirection = false,
       assert(size == null || (size >= 0 && size < double.infinity)),
       assert(fill == null || (fill >= 0 && fill <= 1)),
       assert(weight == null || (weight > 0 && weight < double.infinity)),
       assert(grade == null || (grade > double.negativeInfinity && grade < double.infinity)),
       assert(opticalSize == null || (opticalSize > 0 && opticalSize < double.infinity)),
       super(child: child);

  /// 按 `图标集:图标名` 加载图标，例如 `const Icon.iconify('mdi:home')`。
  /// 未指定 [loader] 时，优先复用 el_gen:icons 打包的同名图标。
  const Icon.iconify(
    String this.name, {
    super.key,
    this.size,
    this.color,
    this.textDirection,
    this.matchTextDirection = false,
    this.applyTextScaling = false,
    super.style,
    this.placeholder,
    this.error,
    this.loader,
  }) : svgSource = null,
       fill = null,
       weight = null,
       grade = null,
       opticalSize = null,
       fontWeight = null,
       assert(size == null || (size >= 0 && size < double.infinity));

  /// 直接绘制完整的 `<svg>…</svg>` 字符串，不查询图标包或请求 Iconify。
  /// 使用 `currentColor` 跟随图标色；固定颜色按原稿绘制。
  const Icon.svg(
    String this.svgSource, {
    super.key,
    this.size,
    this.color,
    this.textDirection,
    this.matchTextDirection = false,
    this.applyTextScaling = false,
    super.style,
    this.placeholder,
    this.error,
  }) : name = null,
       loader = null,
       fill = null,
       weight = null,
       grade = null,
       opticalSize = null,
       fontWeight = null,
       assert(size == null || (size >= 0 && size < double.infinity));

  /// 字体字形，仅默认构造使用。
  @override
  IconData? get child => super.child as IconData?;

  /// Iconify 名称，仅 [Icon.iconify] 使用。
  final String? name;

  /// 内联 SVG 源码，仅 [Icon.svg] 使用。
  final String? svgSource;

  /// 接收去除首尾空白的合法名称，返回完整 SVG。适合需要鉴权或自定义协议的后端。
  /// 指定后不参与静态打包，不查询默认资源，失败时显示 [error]，不回退到公共服务。
  /// 相同函数和名称共享请求与内存缓存，建议使用稳定的函数引用。
  final Future<String> Function(String name)? loader;

  /// 矢量图标加载中的占位组件，默认留空。
  final Widget? placeholder;

  /// 名称无效、下载或解析失败时显示的组件，默认留空。
  final Widget? error;

  /// 图标正方形的边长，缺省继承 iconSize，父级约束仍可限制最终尺寸。
  final double? size;

  /// 图标颜色，缺省继承独立的图标色通道。彩色 SVG 保留自身配色。
  final Color? color;

  /// 可变图标字体的填充程度，范围为 0 到 1。
  final double? fill;

  /// 可变图标字体的 wght 轴，必须大于 0。
  final double? weight;

  /// 可变图标字体的 GRAD 轴，用于细调笔画粗细。
  final double? grade;

  /// 可变图标字体的 opsz 轴，必须大于 0。
  final double? opticalSize;

  /// 图标字体字重，默认普通字重，不继承正文的粗体。
  final FontWeight? fontWeight;

  /// 覆盖阅读方向；声明了方向性的字体图标在 RTL 下自动镜像。
  final TextDirection? textDirection;

  /// 矢量图标在从右到左的排版中水平镜像。字体图标遵循 [IconData.matchTextDirection]。
  final bool matchTextDirection;

  /// 是否随系统文字缩放，同时调整字形和占位，默认关闭。
  final bool applyTextScaling;

  /// 字体图标的可变轴不继承正文设置。
  List<FontVariation> get _variations => [
    if (fill != null) FontVariation('FILL', fill!),
    if (weight != null) FontVariation('wght', weight!),
    if (grade != null) FontVariation('GRAD', grade!),
    if (opticalSize != null) FontVariation('opsz', opticalSize!),
  ];

  @override
  RenderObjectElement createElement() => _IconElement(this);

  /// 普通字形直接写入段落；矢量与空占位按中线对齐，需保留节点的字形提供真实基线。
  @internal
  @override
  InlineSpan toInlineSpan() {
    final glyph = child;
    if (glyph == null) return SelfScaledWidgetSpan.middle(this);
    if (key != null || glyph.matchTextDirection) return SelfScaledWidgetSpan.baseline(this);
    final s = style;
    if (s != null) {
      final glyphStyle = Style(
        iconSize: s.iconSize,
        iconColor: s.iconColor,
        fontWeight: s.fontWeight,
        fontVariationSettings: s.fontVariationSettings,
        textShadow: s.textShadow,
      );
      if (s != glyphStyle) return SelfScaledWidgetSpan.baseline(this);
    }
    return FontIconSpan(
      glyph,
      size: s?.iconSize ?? size,
      color: s?.iconColor ?? color,
      weight: s?.fontWeight ?? fontWeight,
      variations: s?.fontVariationSettings ?? _variations,
      shadows: s?.textShadow,
      scaler: applyTextScaling ? null : TextScaler.noScaling,
    );
  }
}

/// 直接向 Div 提交图标样式和载荷，不再为每个图标额外挂载一层 Widget。
class _IconElement extends DivElement {
  _IconElement(Icon super.widget);

  Icon get _icon => widget as Icon;

  @override
  Style get widgetStyle {
    final icon = _icon;
    final vector = icon.name != null || icon.svgSource != null;
    final scaler = icon.applyTextScaling ? MediaQuery.maybeTextScalerOf(this) : null;
    return Style(
      iconSize: icon.size,
      iconColor: icon.color,
      alignment: .center,
      widthFactor: vector ? 1 : null,
      heightFactor: vector ? 1 : null,
      direction: icon.textDirection,
      fontWeight: vector ? null : icon.fontWeight ?? .normal,
      fontVariationSettings: vector ? null : icon._variations,
      textOptions: TextOptions(textScaler: scaler ?? TextScaler.noScaling),
    ).merge(icon.style);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 像素比、系统缩放与阅读方向是矢量载荷的一部分。
    if (_icon.svgSource != null || _icon.name != null) markContentNeedsBuild();
  }

  @override
  Object resolveContent(Object? child) {
    final icon = _icon;
    final source = icon.name ?? icon.svgSource;
    if (source == null) return child ?? const IconData(0x20);
    return VectorIconData(
      icon.svgSource != null ? IconLoader.svg(source.trim()) : IconLoader.iconify(source.trim(), loader: icon.loader),
      pixelRatio: MediaQuery.maybeDevicePixelRatioOf(this) ?? View.maybeOf(this)?.devicePixelRatio ?? 1,
      matchTextDirection: icon.matchTextDirection,
      fallbackDirection: icon.matchTextDirection ? Directionality.maybeOf(this) : null,
      scaler: renderView.style?.textOptions?.textScaler ?? TextScaler.noScaling,
      placeholder: icon.placeholder,
      error: icon.error,
    );
  }
}
