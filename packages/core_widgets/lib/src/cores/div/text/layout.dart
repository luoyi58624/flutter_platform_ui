part of 'engine.dart';

/// 文本布局使用的系统无障碍设置。
typedef TextAccessibility = ({bool bold, double? lineHeight, double? letterSpacing, double? wordSpacing});

/// 宿主未提供系统无障碍覆盖时使用的默认设置。
const TextAccessibility defaultTextAccessibility = (
  bold: false,
  lineHeight: null,
  letterSpacing: null,
  wordSpacing: null,
);

/// 文本环境节点一次提交的默认值；显式段落样式在排版时覆盖这些值。
typedef TextEnvironment = ({
  TextScaler textScaler,
  TextDirection direction,
  ui.Locale? locale,
  TextHeightBehavior? textHeightBehavior,
  TextAccessibility accessibility,
});

/// 宿主提供已提交样式和本次布局环境。
typedef TextPaintInput = ({
  ResolvedStyle style,
  TextDirection textDirection,
  TextScaler textScaler,
  ui.Locale? locale,
  Offset contentOrigin,
  TextAccessibility accessibility,
  StrutStyle? strutStyle,
  TextWidthBasis textWidthBasis,
  TextHeightBehavior? textHeightBehavior,
});

/// 排版器的输入、配置与测量副本。只读取已提交样式，不解析 Style，也不持有 Element。
extension _Paragraph on TextEngine {
  TextDirection _direction(ResolvedStyle style) => style.inheritedBox.direction ?? _environment?.direction ?? .ltr;

  ui.FlutterView? _attachedView() {
    for (RenderObject? node = _host?.parent; node != null; node = node.parent) {
      if (node is RenderView) return node.flutterView;
    }
    return null;
  }

  /// 组件从可撤销的环境订阅取值；独立 RenderDiv 没有 Element，回退到当前视图。
  TextPaintInput _paintInput({ResolvedStyle? style, Offset? origin}) {
    assert(++BenchmarkProbe.textInputCount > 0);
    final resolved = style ?? _host!.committedResolvedStyle;
    final options = resolved.textOptions;
    final view = _environment == null ? _attachedView() : null;
    final factor = view?.platformDispatcher.textScaleFactor ?? 1;
    return (
      style: resolved,
      textDirection: _direction(resolved),
      textScaler:
          options?.textScaler ?? _environment?.textScaler ?? (isIcon || factor == 1 ? .noScaling : .linear(factor)),
      locale: options?.locale ?? _environment?.locale ?? view?.platformDispatcher.locale,
      accessibility: _environment?.accessibility ?? defaultTextAccessibility,
      strutStyle: options?.strutStyle,
      textWidthBasis: options?.textWidthBasis ?? .parent,
      textHeightBehavior: options?.textHeightBehavior ?? _environment?.textHeightBehavior,
      contentOrigin: origin ?? _host!.contentOrigin,
    );
  }

  /// 正式布局和重绘共用配置；测量副本不会污染主排版器的输入。
  bool _updatePainter(TextPaintInput input) {
    if (_matchesPainter(input)) return false;
    assert(++BenchmarkProbe.textPainterConfigureCount > 0);
    _configuredWeight = isIcon ? null : TextPainter.fontWeightResolver;
    _primary = _configure(_primary, input);
    _configuredAlpha = _textAlpha(input.style);
    return true;
  }

  /// 对照上次实际使用的输入，不为每次布局和绘制另存一份大记录。
  /// 盒尺寸、原点和变量不改变段落配置；透明度可能因选区参与而换合成策略。
  bool _matchesPainter(TextPaintInput next) {
    final old = _input;
    if (old == null || _configuredAlpha == null || _configuredAlpha != _textAlpha(next.style)) return false;
    if (identical(old, next)) return isIcon || _configuredWeight == TextPainter.fontWeightResolver;
    final a = old.style, b = next.style;
    if (!identical(a, b) &&
        (a.textStyle != b.textStyle ||
            a.textAlign != b.textAlign ||
            a.softWrap != b.softWrap ||
            a.textOverflow != b.textOverflow ||
            a.maxLines != b.maxLines ||
            a.textDecorationLine != b.textDecorationLine ||
            a.textBackgroundColor != b.textBackgroundColor ||
            a.inheritedBox != b.inheritedBox ||
            a.textOptions != b.textOptions)) {
      return false;
    }
    return old.textDirection == next.textDirection &&
        old.textScaler == next.textScaler &&
        old.locale == next.locale &&
        (isIcon ||
            _configuredWeight == TextPainter.fontWeightResolver &&
                old.accessibility == next.accessibility &&
                old.strutStyle == next.strutStyle &&
                old.textWidthBasis == next.textWidthBasis &&
                old.textHeightBehavior == next.textHeightBehavior);
  }

  /// 字体图标绕过正文的字重与无障碍覆盖；普通字符串不必先创建一棵原始片段树。
  TextPainter _configure(TextPainter? painter, TextPaintInput input) {
    final style = _baseStyle(input);
    final accessibility = isIcon ? defaultTextAccessibility : input.accessibility;
    final lineHeight = accessibility.lineHeight;
    final letterSpacing = accessibility.letterSpacing;
    final wordSpacing = accessibility.wordSpacing;
    final spacing = lineHeight == null && letterSpacing == null && wordSpacing == null
        ? null
        : TextStyle(height: lineHeight, letterSpacing: letterSpacing, wordSpacing: wordSpacing);
    final strut = isIcon ? null : input.strutStyle;
    final span = isIcon
        ? TextSpan(text: String.fromCharCode((_source as IconData).codePoint), style: style)
        : _source is String && !accessibility.bold && spacing == null
        ? TextSpan(text: _plain, style: style)
        : TextStyleAdapter.resolveSpan(
            structure.span,
            style,
            bold: accessibility.bold,
            spacing: spacing,
            icons: input.style.inheritedBox,
          );
    final align = isIcon ? TextAlign.center : input.style.textAlign ?? .start;
    final basis = isIcon ? TextWidthBasis.parent : input.textWidthBasis;
    final height = isIcon ? null : input.textHeightBehavior;
    final lines = isIcon ? 1 : input.style.maxLines;
    final ellipsis = input.style.textOverflow == .ellipsis ? '…' : null;
    final strutStyle = lineHeight == null ? strut : strut?.merge(.new(height: lineHeight));

    // 首次排版直接构造完整段落。更新和试算则保留原 painter，让 Flutter 判断是否需要重排。
    if (painter == null && !isIcon) {
      return .new(
        text: span,
        textAlign: align,
        textDirection: input.textDirection,
        textScaler: input.textScaler,
        locale: input.locale,
        strutStyle: strutStyle,
        textWidthBasis: basis,
        textHeightBehavior: height,
        maxLines: lines,
        ellipsis: ellipsis,
      );
    }
    final target = painter ?? .new();
    if (isIcon) {
      target.text = span;
    } else {
      target.setText(span);
    }
    return target
      ..textAlign = align
      ..textDirection = input.textDirection
      ..textScaler = input.textScaler
      ..locale = input.locale
      ..strutStyle = strutStyle
      ..textWidthBasis = basis
      ..textHeightBehavior = height
      ..maxLines = lines
      ..ellipsis = ellipsis;
  }

  TextStyle _baseStyle(TextPaintInput input) {
    if (!isIcon) {
      final style = input.style.effectiveTextStyle();
      final alpha = _textAlpha(input.style);
      if (alpha == 255) return style;
      final color = style.color!;
      return style.copyWith(color: color.withValues(alpha: color.a * alpha / 255));
    }
    final icon = _source as IconData;
    return .new(
      inherit: false,
      fontFamily: icon.fontFamily,
      package: icon.fontPackage,
      fontFamilyFallback: icon.fontFamilyFallback,
      fontSize: input.style.inheritedBox.iconSize ?? 24,
      color: input.style.inheritedBox.iconColor,
      height: 1,
      leadingDistribution: .even,
      fontWeight: input.style.textStyle.fontWeight,
      fontVariations: input.style.textStyle.fontVariations,
      shadows: input.style.textStyle.shadows,
    );
  }

  int _textAlpha(ResolvedStyle style) => style.box.opacity == null ? 255 : _host?.contentAlpha(style) ?? 255;

  double _maxWidth(TextPaintInput input, double width) {
    final style = input.style;
    return !isIcon && (style.softWrap != false || style.textOverflow == .ellipsis) ? width : double.infinity;
  }

  /// dry/intrinsic 使用常驻测量副本，不改主排版及子项位置；配置未变时直接复制已解析的文本。
  flutter.TextPainter _probe(TextPaintInput input, BoxConstraints constraints, {bool fillWidth = false}) {
    final painter = _matchesPainter(input) ? _painter.syncMeasurer() : _configure(_painter.measurer, input);
    if (_hasInline) painter.setPlaceholderDimensions(_content!._measure(_host!, painter, constraints, dry: true));
    final tight = fillWidth && input.style.box.alignment == null && constraints.hasBoundedWidth;
    return painter
      ..layout(minWidth: tight ? constraints.maxWidth : 0, maxWidth: _maxWidth(input, constraints.maxWidth));
  }

  /// 重绘只刷新真正失效的配置，单纯换色时保留几何。
  void _refresh(TextPaintInput input) {
    if (!_hasLayout) return;
    final changed = _updatePainter(input);
    _input = input;
    if (!changed) return;
    _painter.refreshLayout();
    _selectionOrNull?.clearPaintCache();
  }

  void _updateFade(TextPaintInput input) {
    overflowShader = null;
    if (_overflow != .fade || !textOverflows) return;
    final probe = TextPainter(
      text: TextSpan(text: '…', style: _painter.text!.style),
      textDirection: input.textDirection,
      textScaler: input.textScaler,
      locale: input.locale,
    )..layout();
    final horizontal = _painter.width > _size.width;
    final start = horizontal
        ? Offset(input.textDirection == .rtl ? probe.width : _size.width - probe.width, 0)
        : Offset(0, _size.height - probe.height / 2);
    final end = horizontal ? Offset(input.textDirection == .rtl ? 0 : _size.width, 0) : Offset(0, _size.height);
    overflowShader = ui.Gradient.linear(start, end, const [.new(0xffffffff), .new(0x00ffffff)]);
    probe.dispose();
  }
}
