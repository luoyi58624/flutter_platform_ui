import 'dart:ui' show ClipOp;

import 'package:android_system_font_weight/android_system_font_weight.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/painting.dart' as flutter show TextPainter;
import 'package:flutter/rendering.dart';

import '../../../foundation/benchmark_probe.dart';
import 'style_adapter.dart' show TextStyleAdapter;

/// Div 的文字排版器：应用全局字重策略，并托管选中字色覆盖层与测量副本。
///
/// 覆盖层和测量副本复制本排版器的文本与段落参数，随本排版器一起释放。
class TextPainter extends flutter.TextPainter {
  /// 创建排版器，并在提供 [text] 时设置默认字重轴。
  TextPainter({
    InlineSpan? text,
    super.textAlign,
    super.textDirection,
    super.textScaler,
    super.maxLines,
    super.ellipsis,
    super.locale,
    super.strutStyle,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.hyphens,
  }) : super(text: _withFontWeight(text));

  /// 根据段落默认样式返回字重轴，每次设置文本调用一次。
  ///
  /// 赋值可替换默认策略，设为 `null` 关闭，赋回 [defaultFontWeightResolver] 恢复。
  /// 回调返回 `null` 时沿用原样式，其余值须符合 [FontVariation.weight] 的范围。
  static double? Function(TextStyle)? fontWeightResolver = defaultFontWeightResolver;

  /// 按 Android 系统实测值补齐字重轴。插件首次读取后缓存，缺档不推算。
  static double? defaultFontWeightResolver(TextStyle style) =>
      AndroidSystemFontWeight.getNativeWeights()[style.fontWeight?.value ?? 400];

  flutter.TextPainter? _overlay;
  Color? _overlayColor;
  TextPainter? _measurer;
  List<PlaceholderDimensions>? _placeholders;
  double _minWidth = 0;
  double _maxWidth = double.infinity;
  bool _hasLayout = false;
  int _layoutCount = 0;

  /// 为原始文本 [span] 提供回调返回的默认字重轴。
  ///
  /// 策略变化后，可重新提交原始文本。
  /// 已解析的文本可以直接赋给 [flutter.TextPainter.text]。
  void setText(InlineSpan? span) => text = _withFontWeight(span);

  /// 首次构造和后续换字共用同一套字重规则。初始文本直接交给父类，不作废空段落。
  static InlineSpan? _withFontWeight(InlineSpan? span) {
    if (span == null) return null;
    final style = span.style ?? const TextStyle();
    final weight = fontWeightResolver?.call(style);
    return weight == null
        ? span
        : TextSpan(
            style: style.copyWith(fontVariations: [.weight(weight)]),
            children: [span],
          );
  }

  @override
  set text(InlineSpan? value) {
    final previous = super.text;
    super.text = value;
    // 只改颜色等绘制属性时父类保留排版，覆盖层仍要按新文本重建。
    if (!identical(super.text, previous)) _discardOverlay();
  }

  @override
  set textWidthBasis(TextWidthBasis value) {
    // 父类在下次排版时才按新基准调整宽度，不经过 markNeedsLayout。
    if (value != textWidthBasis) {
      _hasLayout = false;
      _discardOverlay();
    }
    super.textWidthBasis = value;
  }

  @override
  void markNeedsLayout() {
    assert(++BenchmarkProbe.textPainterInvalidationCount > 0);
    _hasLayout = false;
    _discardOverlay();
    // 字体表变化时配置值可能不变，测量副本也必须丢弃旧字形的排版缓存。
    _measurer?.markNeedsLayout();
    super.markNeedsLayout();
  }

  @override
  void setPlaceholderDimensions(List<PlaceholderDimensions>? value) {
    super.setPlaceholderDimensions(value);
    // 与父类一致：忽略空列表，保留上次生效的尺寸。
    if (value != null && value.isNotEmpty) _placeholders = value;
  }

  @override
  void layout({double minWidth = 0.0, double maxWidth = double.infinity}) {
    // 约束变化时父类可能只调整行宽与对齐偏移，覆盖层要按新约束重新排版。
    if (minWidth != _minWidth || maxWidth != _maxWidth) {
      _minWidth = minWidth;
      _maxWidth = maxWidth;
      _discardOverlay();
    }
    assert(++_layoutCount > 0);
    super.layout(minWidth: minWidth, maxWidth: maxWidth);
    _hasLayout = true;
  }

  /// 选中字色覆盖层：复制当前文本与段落参数，前景色替换为 [textColor]，并清除文字背景。
  ///
  /// 须在 [layout] 之后读取。字色不变时复用上次结果；文本、段落参数、占位尺寸或排版约束
  /// 变化后重新生成。
  flutter.TextPainter selectionOverlay(Color? textColor) {
    final cached = _overlay;
    if (cached != null && _overlayColor == textColor) return cached;
    cached?.dispose();
    assert(++BenchmarkProbe.selectionOverlayLayoutCount > 0);
    final overlay = _copyTo(flutter.TextPainter(), TextStyleAdapter.selectionOverlaySpan(text!, textColor: textColor));
    final placeholders = _placeholders;
    // 父类会保留旧占位尺寸，换成不含占位的文本后不能再转交。
    if (placeholders != null && _placeholderCount(overlay.text!) == placeholders.length) {
      overlay.setPlaceholderDimensions(placeholders);
    }
    _overlayColor = textColor;
    return _overlay = overlay..layout(minWidth: _minWidth, maxWidth: _maxWidth);
  }

  /// 绘制带选区的文字：[rects] 之外绘制本排版器，之内先铺 [selectionColor]，再绘制
  /// [selectionOverlay]。
  ///
  /// [offset] 是文字原点，[rects] 使用画布坐标。[full] 表示选区覆盖全部文字，此时省去正文与裁剪。
  /// [paintLayer] 可分别接管正文和选中覆盖层的绘制；缺省直接绘制。
  void paintWithSelection(
    Canvas canvas,
    Offset offset,
    List<Rect> rects, {
    Color? selectionColor,
    Color? selectedTextColor,
    bool full = false,
    void Function(Canvas canvas, flutter.TextPainter layer, Offset offset)? paintLayer,
  }) {
    final paint = paintLayer ?? _paintLayer;
    if (rects.isEmpty) {
      paint(canvas, this, offset);
      return;
    }
    if (!full) {
      canvas.save();
      for (final rect in rects) {
        canvas.clipRect(rect, clipOp: ClipOp.difference, doAntiAlias: false);
      }
      paint(canvas, this, offset);
      canvas.restore();
    }
    if (selectionColor != null) {
      final background = Paint()
        ..color = selectionColor
        ..isAntiAlias = false;
      for (final rect in rects) {
        canvas.drawRect(rect, background);
      }
    }
    final overlay = selectionOverlay(selectedTextColor);
    if (full) {
      paint(canvas, overlay, offset);
      return;
    }
    final clip = Path();
    for (final rect in rects) {
      clip.addRect(rect);
    }
    canvas.save();
    canvas.clipPath(clip, doAntiAlias: false);
    paint(canvas, overlay, offset);
    canvas.restore();
  }

  /// 常驻的测量副本，供 dry layout、固有尺寸等探测排版复用，不影响本排版器的排版结果。
  ///
  /// 首次读取时创建，随本排版器释放；需要与本排版器不同的配置时可以直接改写。
  TextPainter get measurer => _measurer ??= .new();

  /// 把文本与段落参数复制到 [measurer] 并返回它；占位尺寸与排版约束由调用方设置。
  ///
  /// 参数未变时各属性保持原值，副本沿用上次的排版缓存。
  TextPainter syncMeasurer() => _copyTo(measurer, text);

  T _copyTo<T extends flutter.TextPainter>(T target, InlineSpan? text) => target
    ..text = text
    ..textAlign = textAlign
    ..textDirection = textDirection
    ..textScaler = textScaler
    ..maxLines = maxLines
    ..ellipsis = ellipsis
    ..locale = locale
    ..strutStyle = strutStyle
    ..textWidthBasis = textWidthBasis
    ..textHeightBehavior = textHeightBehavior
    ..hyphens = hyphens;

  void _discardOverlay() {
    _overlay?.dispose();
    _overlay = null;
  }

  static void _paintLayer(Canvas canvas, flutter.TextPainter layer, Offset offset) => layer.paint(canvas, offset);

  static int _placeholderCount(InlineSpan span) {
    var count = 0;
    span.visitChildren((child) {
      if (child is PlaceholderSpan) count++;
      return true;
    });
    return count;
  }

  @override
  void dispose() {
    _discardOverlay();
    _measurer?.dispose();
    _measurer = null;
    super.dispose();
  }
}

/// 文本内核读取主段落的实际排版情况；不导出到组件入口。
@internal
extension ParagraphLayout on TextPainter {
  /// 文本与参数的变化是否仍允许使用上次的几何，由 Flutter 自己的失效通知决定。
  bool get hasLayout => _hasLayout;

  /// 约束变化或排版失效才重排。省略宽度时沿用原约束，换色由 Flutter 在 paint 时更新字形。
  void refreshLayout({double? minWidth, double? maxWidth}) {
    minWidth ??= _minWidth;
    maxWidth ??= _maxWidth;
    if (!_hasLayout || minWidth != _minWidth || maxWidth != _maxWidth) layout(minWidth: minWidth, maxWidth: maxWidth);
  }

  /// 主排版器的 layout 调用次数，不含测量副本及选区覆盖层。
  int get debugLayoutCount => _layoutCount;
}
