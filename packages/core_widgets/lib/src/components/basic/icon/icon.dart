import 'package:flutter/foundation.dart' show internal;

import 'package:core_widgets/flutter_widgets.dart';

import '../../../cores/div/element/element.dart' show DivElement;
import '../../../cores/div/icon/engine.dart' show VectorIconData;
import '../../../cores/div/index.dart' show Div;
import '../../../cores/div/text/icon_span.dart' show FontIconSpan;
import '../../../cores/div/text/inline.dart' show InlineSpanProvider, SelfScaledWidgetSpan;
import '../../../styles/style/style.dart' show Style, TextOptions;
import 'loader.dart' show IconLoader;

part 'element.dart';

/// 字体图标、[Icon.iconify] 名称图标或 [Icon.svg] 内联矢量图标。
///
/// 默认继承 [Style.iconSize] 和 [Style.iconColor]。可用 [size] 和 [color] 单独指定，
/// 同时设置时以 [style] 中的图标尺寸和颜色为准。默认不随系统文字缩放，见 [applyTextScaling]。
///
/// 独立图标在正方形内居中绘制，矢量图标加载前后占用相同空间。
/// 混排时普通字体图标按文字基线排版，矢量图标与文字中线对齐。
/// [Div] 会将普通字符串视为文字，传入图标名称时请显式使用 [Icon.iconify]。
class Icon extends Div implements InlineSpanProvider {
  /// 绘制字体图标，例如 `Icon(Icons.home)`。传 null 仅保留尺寸。
  /// 使用 Material 字体图标时，可单独导入 `import 'package:flutter/material.dart' show Icons;`。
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

  /// 按 `图标集:图标名` 加载 [Iconify](https://icon-sets.iconify.design/) 图标。
  ///
  /// 例如 `const Icon.iconify('mdi:home')`。冒号两侧由小写字母和数字组成，
  /// 可用短横线分隔单词。不接受 URL；名称无效时直接显示 [error]。
  ///
  /// 未指定 [loader] 时，先按名称查找包内图标。即使名称来自运行时，也能复用
  /// `el_gen:icons` 打包的同名资源。未命中时才请求配置的镜像或默认的
  /// `api.iconify.design`。首次离线使用时，请预先打包图标或改用 [Icon.svg]。
  ///
  /// ```dart
  /// Icon.iconify(
  ///   'lucide:settings',
  ///   size: 20,
  ///   placeholder: const Icon(Icons.more_horiz),
  ///   error: const Icon(Icons.help_outline),
  /// )
  /// ```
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

  /// 绘制完整的 SVG 源码，不接受文件名、URL 或单独的路径数据。
  ///
  /// 首次使用时编译，相同源码共享内存缓存，不查询图标包或请求 Iconify。
  /// 混合配色时，只有 `currentColor` 随图标色变化，固定颜色保持不变。
  ///
  /// ```dart
  /// const Icon.svg(
  ///   '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="9" fill="currentColor"/></svg>',
  ///   color: Color(0xff409eff),
  /// )
  /// ```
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
  ///
  /// 例如 `Icon.iconify('company:report', loader: iconService.loadSvg)`。
  /// 相同回调和名称共享请求与内存缓存。切换租户或数据源时请换用新的回调，
  /// 避免复用旧图标。需要持久化时由回调自行处理。
  ///
  /// 指定后跳过静态打包和默认加载流程。请求失败或超时只显示 [error]，不回退到公共服务。
  final Future<String> Function(String name)? loader;

  /// 矢量图标加载中的占位组件，默认留空。
  final Widget? placeholder;

  /// 名称无效、下载或解析失败时显示的组件，默认留空。
  final Widget? error;

  /// 图标正方形的边长，缺省继承 iconSize，父级约束仍可限制最终尺寸。
  final double? size;

  /// 图标颜色，缺省继承 [Style.iconColor]。SVG 中显式指定的固定颜色不受影响。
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
  DivElement createElement() => _IconElement(this);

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
