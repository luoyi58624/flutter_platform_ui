part of 'index.dart';

extension on _ToolbarState {
  /// 经典栏使用一整块底色与顶部发丝线。分隔仅改变命中范围，不额外绘制分组外壳。
  _ToolbarSkin _ios18(StyleContext vars) {
    final high = MediaQuery.highContrastOf(context);
    return (
      normal: (local) => local.primary,
      background: .new(
        bgColor: high ? vars.bgColor : vars.bgColor.withValues(alpha: .9),
        backdropFilter: high ? null : GlassSurface.fallback,
        border: .only(borderTop: .new(borderWidth: .5, borderColor: CupertinoColors.separator.resolveFrom(context))),
      ),
    );
  }
}
