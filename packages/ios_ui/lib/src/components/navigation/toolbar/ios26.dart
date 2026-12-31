part of 'index.dart';

extension on _ToolbarState {
  /// 工具栏本身透明，未选中的普通操作使用正文色。
  _ToolbarSkin get _ios26 => (normal: (local) => local.textColor, background: const .new());
}

extension on _ToolsGroupState {
  /// 每个分组只采样自己的胶囊范围。
  Style _capsule(BuildContext context) {
    final glass = widget.skin.canUseGlass(context);
    final surface = CupertinoTheme.of(context).barBackgroundColor ?? Div.of(context).cardColor;
    return .new(
      padding: const .all(4),
      borderRadius: .circular(999),
      bgColor: glass ? surface.withValues(alpha: .68) : surface,
      backdropFilter: glass ? glassFilter : null,
      boxShadow: glass ? GlassSurface.reflections : null,
    );
  }
}
