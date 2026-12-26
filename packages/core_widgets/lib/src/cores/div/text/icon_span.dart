import 'dart:ui' as ui show ParagraphBuilder;

import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart' show IconData;
import '../../../styles/style/resolved.dart' show InheritedBox;

/// 行内字形直接写入段落。字号和颜色延迟到排版时解析，跟随宿主的图标通道。
final class FontIconSpan extends TextSpan {
  FontIconSpan(
    IconData icon, {
    double? size,
    Color? color,
    FontWeight? weight,
    List<FontVariation>? variations,
    List<Shadow>? shadows,
    this.scaler = TextScaler.noScaling,
  }) : super(
         text: String.fromCharCode(icon.codePoint),
         semanticsLabel: '',
         style: TextStyle(
           inherit: false,
           fontFamily: icon.fontFamily,
           package: icon.fontPackage,
           fontFamilyFallback: icon.fontFamilyFallback,
           fontSize: size,
           color: color,
           height: 1,
           leadingDistribution: .even,
           fontWeight: weight ?? .normal,
           fontStyle: .normal,
           fontVariations: variations,
           letterSpacing: 0,
           shadows: shadows,
         ),
       );

  const FontIconSpan._(this.scaler, String text, TextStyle style) : super(text: text, style: style, semanticsLabel: '');

  /// null 表示跟随段落缩放，否则使用图标自己的缩放策略。
  final TextScaler? scaler;

  /// 补齐未指定的图标字号和颜色，不改变原声明。
  FontIconSpan resolve(InheritedBox box) {
    final glyph = style!;
    if (glyph.color != null && glyph.fontSize != null) return this;
    return FontIconSpan._(
      scaler,
      text!,
      glyph.copyWith(fontSize: glyph.fontSize ?? box.iconSize, color: glyph.color ?? box.iconColor),
    );
  }

  @override
  void build(
    ui.ParagraphBuilder builder, {
    TextScaler textScaler = TextScaler.noScaling,
    List<PlaceholderDimensions>? dimensions,
  }) => super.build(builder, textScaler: scaler ?? textScaler, dimensions: dimensions);

  /// 复制时沿用行内占位符过滤规则。补充平面字形占两个 UTF-16 偏移，不能只留一个位置。
  @override
  void computeToPlainText(StringBuffer buffer, {bool includeSemanticsLabels = true, bool includePlaceholders = true}) {
    if (!includeSemanticsLabels && includePlaceholders) buffer.write('\ufffc' * text!.length);
  }

  @override
  RenderComparison compareTo(InlineSpan other) =>
      other is FontIconSpan && scaler != other.scaler ? .layout : super.compareTo(other);

  @override
  bool operator ==(Object other) => other is FontIconSpan && scaler == other.scaler && super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, scaler);
}
