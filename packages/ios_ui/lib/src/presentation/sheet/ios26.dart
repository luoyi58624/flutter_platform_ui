part of 'index.dart';

extension<T> on CupertinoSheetRoute<T> {
  /// 半高时悬浮，拉到最高档时底部圆角和外边距连续收回。
  _SheetFrame _ios26(Color color, double radius, double fraction, {required bool glass}) {
    final floating = (2 - fraction * 2).clamp(0.0, 1.0);
    return (
      gap: 10 * floating,
      surface: .new(
        bgColor: glass ? color.withValues(alpha: .92) : color,
        clipBehavior: .antiAlias,
        borderRadius: .vertical(top: .circular(radius), bottom: .circular(radius * floating)),
        backdropFilter: glass ? GlassSurface.fallback : null,
        boxShadow: glass ? GlassSurface.reflections : null,
      ),
    );
  }
}
