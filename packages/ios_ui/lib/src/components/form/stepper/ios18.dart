part of 'index.dart';

extension on _StepperState {
  /// 经典步进器使用连续的浅色底板，按下只加深当前半边。
  _StepperSkin _ios18(StyleContext vars) => (
    rail: .new(padding: const .all(2), borderRadius: .circular(11), bgColor: vars.textColor.withValues(alpha: .085)),
    pressed: .new(bgColor: vars.textColor.withValues(alpha: .1)),
  );
}
