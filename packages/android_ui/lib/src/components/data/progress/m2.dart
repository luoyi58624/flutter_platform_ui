part of 'index.dart';

extension on AndroidProgress {
  Widget _buildM2(BuildContext context) {
    final theme = Div.of(context);
    final ink = color ?? theme.primary;
    final total = max.isFinite && max > 0 ? max : 100.0;
    final amount = value?.isFinite == true ? value!.clamp(0.0, total) : null;
    final surface = (shape == .line ? Style(height: 4, borderRadius: .circular(2)) : Style(width: 40, height: 40))
        .merge(theme.getStyle(Tokens.progress))
        .merge(style);
    return Div(
      semantics: .new(label: semanticLabel, value: amount == null ? null : '${(amount / total * 100).round()}%'),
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
  }
}
