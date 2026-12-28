part of 'element.dart';

/// 只在测试中显式导入。模拟调用方与环境的输入，走真实的批提交入口。
@visibleForTesting
extension DivElementTestAccess on DivElement {
  ({int children, bool ticker, bool ticking, bool input, bool state, bool timeline}) get resourcesForTest => (
    children: switch (_styleChildren) {
      final Set<DivElement> children => children.length,
      DivElement() => 1,
      _ => 0,
    },
    ticker: _timeline?._tickerModeNotifier != null,
    ticking: (_timeline?._animDriver?.ticking ?? false) || (_timeline?._keyframeRunner?.ticking ?? false),
    input: _input != null,
    state: _stateSource != null,
    timeline: _timeline != null,
  );

  bool get hasActiveAnimationsForTest => _timeline?._hasActiveAnimations ?? false;
  DivElement? get parentForTest => _styleParent;
  int get stateBitsForTest => _stateBits;

  /// 在已有输入上替换声明，不经过 Widget 重建（测试同步重入与中间帧）。
  void replaceStyleForTest(Style? style) => _replaceStyle(style, StyleVariants.variantStatesMaskOf(style));

  void setDarkForTest(bool value) => _setVisualState(.dark, value);
  void setDisabledForTest(bool value) => _changeDisabled(value);
  void setEventForTest(Event? event) => _updateEvent(event);
}
