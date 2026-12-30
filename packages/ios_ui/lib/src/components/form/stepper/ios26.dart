part of 'index.dart';

extension on _StepperState {
  /// 左右操作共享一个胶囊镜片，局部高光只跟随命中的操作。
  _StepperSkin _ios26(StyleContext vars, {required bool glass}) => (
    rail: .new(
      padding: const .all(2),
      borderRadius: .circular(22),
      bgColor: glass ? vars.cardColor.withValues(alpha: .72) : vars.textColor.withValues(alpha: .085),
      backdropFilter: glass ? glassFilter : null,
      boxShadow: glass ? GlassSurface.reflections : null,
    ),
    pressed: .new(
      bgColor: vars.textColor.withValues(alpha: .1),
      gradient: glass ? GlassSurface.glow(.topCenter, dark: vars.isDark) : null,
    ),
  );
}
