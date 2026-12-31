part of 'index.dart';

extension on _SwipeState {
  /// 只给操作按钮添加胶囊和高光，不改变滑动距离及整滑执行阈值。
  _ActionSkin _ios26(StyleContext vars, {required bool glass}) => (
    margin: const .symmetric(horizontal: 3, vertical: 4),
    radius: .circular(999),
    shadow: glass ? GlassSurface.reflections : null,
    pressed: .new(opacity: .78, gradient: glass ? GlassSurface.glow(.topCenter, dark: vars.isDark) : null),
  );
}
