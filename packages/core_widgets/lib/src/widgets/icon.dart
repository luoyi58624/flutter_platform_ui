import 'dart:convert';

import 'package:el_annotation/el_annotation.dart' show $ElIconify;
import 'package:flutter/foundation.dart' show SynchronousFuture, immutable, internal;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import '../../flutter_widgets.dart';
import '../cores/div/element/element.dart' show DivElement;
import '../cores/div/icon/engine.dart' show VectorIconData;
import '../cores/div/icon/resource.dart' show VectorIconResource, VectorIconSource;
import '../cores/div/index.dart' show Div;
import '../cores/div/style/style.dart' show Style, TextOptions;
import '../cores/div/text/icon_span.dart' show FontIconSpan;
import '../cores/div/text/inline.dart' show InlineSpanProvider, SelfScaledWidgetSpan;
import '../cores/image/provider_resolver_stub.dart'
    if (dart.library.io) '../cores/image/provider_resolver_io.dart'
    as network;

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
      icon.svgSource != null ? _IconLoader.svg(source.trim()) : _IconLoader.iconify(source.trim(), loader: icon.loader),
      pixelRatio: MediaQuery.maybeDevicePixelRatioOf(this) ?? View.maybeOf(this)?.devicePixelRatio ?? 1,
      matchTextDirection: icon.matchTextDirection,
      fallbackDirection: icon.matchTextDirection ? Directionality.maybeOf(this) : null,
      scaler: renderView.style?.textOptions?.textScaler ?? TextScaler.noScaling,
      placeholder: icon.placeholder,
      error: icon.error,
    );
  }
}

typedef _IconBundle = ({Uri? baseUrl, Map<String, dynamic> icons});

/// 内联源码、自定义加载器与默认 Iconify 服务共用编译、请求合并和内存缓存。
@immutable
final class _IconLoader implements VectorIconSource {
  const _IconLoader.iconify(this.value, {this.loader}) : isSvg = false;
  const _IconLoader.svg(this.value) : isSvg = true, loader = null;

  final String value;
  final bool isSvg;
  final Future<String> Function(String name)? loader;

  // 同一来源的挂载、更新和并发请求复用资源，不混用不同后端的同名图标。
  @override
  bool operator ==(Object other) =>
      other is _IconLoader && value == other.value && isSvg == other.isSvg && loader == other.loader;

  @override
  int get hashCode => Object.hash(value, isSvg, loader);

  static final _pending = <_IconLoader, Future<VectorIconResource>>{};
  static final _cache = <_IconLoader, VectorIconResource>{};
  static final _bundle = _readBundle();
  static const _IconBundle _empty = (baseUrl: null, icons: {});
  // 宿主的资源转换器使用 el_ui 自带的模板，产物保留相同的包资源路径。
  static const _asset = 'packages/el_flutter/assets/el_icons.json';
  static const _capacity = 128;
  static const _timeout = Duration(seconds: 10);

  /// 名称无效时同步返回 null。只缓存原图，样式、尺寸不同的实例共用同一次请求。
  @override
  Future<VectorIconResource>? resolve(Color color) {
    final source = _cache.remove(this);
    if (source != null) {
      _cache[this] = source;
      return SynchronousFuture(source);
    }
    if (!isSvg && !$ElIconify.isValidName(value)) return null;
    return _pending[this] ??= _resolve(color).whenComplete(() {
      _pending.remove(this);
    });
  }

  /// Debug 也读取应用配置，但不触发静态打包。已声明的私有配置读取失败时不能回退到公网。
  static Future<_IconBundle> _readBundle() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (manifest.getAssetVariants(_asset) == null) return _empty;
    final json = jsonDecode(await rootBundle.loadString(_asset, cache: false)) as Map<String, dynamic>;
    return (baseUrl: $ElIconify.baseUrl(json), icons: json);
  }

  /// 内联和自定义来源不访问应用资源或默认服务；只有成功编译的图标才写入缓存。
  Future<VectorIconResource> _resolve(Color color) async {
    final name = value;
    final custom = loader;
    final VectorIconResource svg;
    if (isSvg) {
      svg = await _compile('inline', name, color);
    } else if (custom != null) {
      svg = await _compile(name, await custom(name).timeout(_timeout), color);
    } else {
      final bundle = await _bundle;
      svg = switch (bundle.icons[name]) {
        {'vec': final String data, 'tint': final bool tint} => VectorIconResource(name, base64Decode(data), tint: tint),
        {'svg': final String source} => await _compile(name, source, color),
        _ => await _download(name, $ElIconify.uri(name, baseUrl: bundle.baseUrl)!, color),
      };
    }
    if (_cache.length >= _capacity) _cache.remove(_cache.keys.first);
    _cache[this] = svg;
    return svg;
  }

  static Future<VectorIconResource> _compile(String name, String source, Color color) {
    final svg = $ElIconify.parseSource(source);
    return VectorIconResource.compile(name, svg.source, tint: svg.tint, currentColor: svg.mixed ? color : null);
  }

  /// 校验并编译成功后才允许磁盘缓存接收原文。
  static Future<VectorIconResource> _download(String name, Uri uri, Color color) {
    return network.decodeNetworkImage(uri, (bytes) => _compile(name, utf8.decode(bytes), color), timeout: _timeout);
  }
}
