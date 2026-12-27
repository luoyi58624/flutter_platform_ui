part of 'icon.dart';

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
      scaler: renderDiv.committedResolvedStyle.textOptions?.textScaler ?? TextScaler.noScaling,
      placeholder: icon.placeholder,
      error: icon.error,
    );
  }
}
