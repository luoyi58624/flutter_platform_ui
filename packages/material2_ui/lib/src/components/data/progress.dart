import 'package:material2_ui/src/core.dart';
import 'package:flutter/widgets.dart' as flutter show Semantics;

import '../../theme.dart';

/// Material 2 进度条。动画和边界处理复用 [Progress]，默认使用主色。
class M2Progress extends StatelessWidget {
  const M2Progress({
    super.key,
    this.value,
    this.max = 100,
    this.buffer,
    this.color,
    this.trackColor,
    this.style,
    this.duration = const Duration(milliseconds: 200),
    this.semanticLabel,
    this.contentBuilder,
  }) : shape = .line,
       strokeWidth = null;

  /// 环形进度，默认直径 40，省略 value 时显示不确定加载动画。
  const M2Progress.circle({
    super.key,
    this.value,
    this.max = 100,
    this.buffer,
    this.color,
    this.trackColor,
    this.style,
    this.duration = const Duration(milliseconds: 200),
    this.semanticLabel,
    this.contentBuilder,
    this.strokeWidth = 4,
  }) : shape = .circle,
       assert(strokeWidth == null || strokeWidth > 0 && strokeWidth < double.infinity);

  /// 完成量，null 或非有限值表示不确定进度。
  final double? value;

  /// 总量，非正或非有限值回退为 100。
  final double max;

  /// 缓冲量，与完成量使用相同单位。
  final double? buffer;

  /// 完成层颜色，默认跟随当前 M2 主色。
  final Color? color;

  /// 轨道颜色，默认是完成层的 24% 透明色。
  final Color? trackColor;

  /// 条形默认高 4；圆环默认 40×40，可覆盖尺寸与圆角。
  final Style? style;

  /// 圆环线宽。
  final double? strokeWidth;

  /// 跟手场景使用 Duration.zero，不重新实现进度时钟。
  final Duration duration;

  /// 进度的读屏名称，确定进度还会提供百分比。
  final String? semanticLabel;

  /// 可选的尾部或圆环中心内容，接收规范化进度。
  final Widget Function(BuildContext context, ProgressValue value)? contentBuilder;

  /// 条形或环形，由构造函数决定。
  final ProgressShape shape;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final theme = Div.of(context);
    final ink = color ?? theme.primary;
    final total = max.isFinite && max > 0 ? max : 100.0;
    final amount = value?.isFinite == true ? value!.clamp(0.0, total) : null;
    final surface = (shape == .line ? Style(height: 4, borderRadius: .circular(2)) : Style(width: 40, height: 40))
        .merge(theme.getVar<Style>(M2Progress))
        .merge(style);
    return flutter.Semantics(
      label: semanticLabel,
      value: amount == null ? null : '${(amount / total * 100).round()}%',
      child: Progress(
        shape: shape,
        reverse: shape == .line && Directionality.maybeOf(context) == .rtl,
        value: value,
        max: max,
        buffer: buffer,
        color: ink,
        trackColor: trackColor ?? ink.withValues(alpha: ink.a * .24),
        bufferColor: ink.withValues(alpha: ink.a * .36),
        style: surface,
        strokeWidth: strokeWidth,
        duration: duration,
        contentBuilder: contentBuilder,
      ),
    );
  });
}
