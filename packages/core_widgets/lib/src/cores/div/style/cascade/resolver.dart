import '../../../../../flutter_widgets.dart' show BuildContext;
import '../../../../styles/style/resolved.dart';
import '../../../../styles/style/style.dart';
import '../../breakpoint.dart' show BreakpointProvider;
import '../../theme_mode.dart' show ThemeModeProvider;
import '../internal/bit_mask.dart';
import '../internal/field_spec.dart';
import '../resolved/builder.dart';
import '../resolved/inherited_vars.dart';
import '../state/state.dart' show DivState;
import 'spec.dart';

/// 按优先级应用声明，构建本节点的样式。
/// 未覆写的继承字段组直接借用父级引用，声明按后写覆盖前写处理。
class StyleResolver {
  const StyleResolver._();

  /// 主题和断点占用的状态位。断点位与 [DivState.xs] 到 [DivState.xl] 同序。
  static final int environmentMask = (1 << DivState.dark.index) | (BreakpointProvider.allBits << DivState.xs.index);

  /// 只订阅样式及其嵌套变体声明的明暗与断点，未声明时不读取作用域。
  static int readEnvironmentStates(BuildContext context, Style? style) {
    assert(DivState.xl.index - DivState.xs.index == 4);
    final mask = StyleSpec.variantStatesMaskOf(style);
    if ((mask & environmentMask) == 0) return 0;
    final dark = 1 << DivState.dark.index;
    var states = (mask & dark) != 0 && ThemeModeProvider.isDark(context) ? dark : 0;
    final levels = (mask >> DivState.xs.index) & BreakpointProvider.allBits;
    if (levels != 0) states |= BreakpointProvider.matchOf(context, levels) << DivState.xs.index;
    return states;
  }

  /// 按当前状态与继承样式解析字段。
  static ResolvedStyle resolve({
    required Style? style,
    required ResolvedStyle? parent,
    required int state,
    InheritedVars? previousVars,
  }) {
    final selection = StyleSpec.selectionOf(style, state);
    final builder = ResolvedStyleBuilder.fromParent(
      parent,
      local: ResolvedStyle.localValues(
        options: style?.options,
        textOptions: style?.textOptions,
        userSelect: style?.userSelect,
        selectionColor: selection?.color,
        selectionBackgroundColor: selection?.bgColor,
      ),
    );
    void apply(Style style) {
      builder.mergeVars(style.vars);
      for (final (field, value) in StyleSpec.of(style).declarations) {
        FieldSpecs.of(field).write(builder, value);
      }
    }

    if (style != null) {
      apply(style);
      for (final variant in StyleSpec.activeVariantsOf(style, state)) {
        apply(variant);
      }
    }
    if (previousVars != null) builder.stabilizeVars(previousVars);
    return builder.build();
  }

  /// 当前层显式声明的继承字段，供后代传播时截断。
  static FieldMask explicitInheritedMask(Style? style) =>
      style == null ? FieldMask.empty : FieldMask.and(StyleSpec.of(style).declaredMask, inheritedFieldsMask);

  /// 声明树是否通过焦点变体显式要求当前节点可聚焦。
  static bool hasFocusableVariantOf(Style? style) =>
      (StyleSpec.variantStatesMaskOf(style) & ((1 << DivState.focused.index) | (1 << DivState.focusVisible.index))) !=
      0;
}
