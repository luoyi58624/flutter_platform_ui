import '../../../../../flutter_widgets.dart' show BuildContext;
import '../cascade/spec.dart' show StyleSpec;
import '../state/state.dart' show DivState;
import '../../../../styles/style/style.dart' show Style;
import 'breakpoint.dart' show BreakpointProvider;
import 'theme_mode.dart' show ThemeModeProvider;

/// 响应式状态掩码，随枚举位次生成，避免与交互状态串位。
final int _responsiveStateMask =
    (1 << DivState.xs.index) |
    (1 << DivState.sm.index) |
    (1 << DivState.md.index) |
    (1 << DivState.lg.index) |
    (1 << DivState.xl.index);

/// 由主题与断点作用域提供的状态位。
final int environmentStateMask = (1 << DivState.dark.index) | _responsiveStateMask;

/// 明暗与断点等环境状态位的读取入口。
abstract final class EnvironmentStates {
  /// 按 [style] 声明的变体读取明暗与断点状态，只订阅实际用到的作用域。
  ///
  /// 声明 onDark 时订阅最近 ThemeModeProvider，没有作用域时跟随平台明暗；声明 xs 到 xl 时只订阅对应档位。
  /// 未声明的状态位始终为 0，不登记依赖。
  static int read(BuildContext context, Style? style) {
    // DivState 的 xs 到 xl 与 BreakpointProvider 命中位同序且连续，移位即可互转。
    assert(DivState.xl.index - DivState.xs.index == 4);
    final mask = StyleSpec.variantStatesMaskOf(style);
    if ((mask & environmentStateMask) == 0) return 0;
    final dark = 1 << DivState.dark.index;
    var states = (mask & dark) != 0 && ThemeModeProvider.isDark(context) ? dark : 0;
    final levels = (mask >> DivState.xs.index) & BreakpointProvider.allBits;
    if (levels != 0) states |= BreakpointProvider.matchOf(context, levels) << DivState.xs.index;
    return states;
  }
}
