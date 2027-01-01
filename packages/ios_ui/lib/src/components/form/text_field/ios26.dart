part of 'index.dart';

extension on IosInputState {
  /// 只有可用的搜索框才采样背景，覆盖圆角时退回普通模糊。
  _FieldSkin _ios26(StyleContext vars, {required bool search, required bool contrast}) {
    final glass = search && !contrast && !disabled;
    return (
      minHeight: 44,
      inset: 14,
      radius: search ? 999 : 14,
      fill: glass ? vars.cardColor.withValues(alpha: .72) : vars.cardColor,
      edge: null,
      filter: glass ? (needsLens ? glassFilter : GlassSurface.fallback) : null,
      shadow: glass ? GlassSurface.reflections : null,
    );
  }
}
