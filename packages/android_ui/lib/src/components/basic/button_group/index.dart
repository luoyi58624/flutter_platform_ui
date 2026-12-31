import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart'
    show ButtonGroup, ButtonGroupItemBuilder, ButtonGroupItemState, ButtonGroupItemStyleBuilder;

import '../../../commons/ripple/index.dart';
import '../button/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 连续按钮组。模型、数量限制、键盘和焦点完全复用基础组。
///
/// 与 [Button] 共享 [Tokens.button]，通过 [style] 和 [itemStyle] 局部覆盖。
class AndroidButtonGroup<T> extends ButtonGroup<T> {
  /// 普通命令组，onPressed 定义各项动作。
  const AndroidButtonGroup({
    super.key,
    required super.items,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  });

  /// 单选组，支持基础表单接管及再次点击取消选择。
  const AndroidButtonGroup.single({
    super.key,
    required super.items,
    super.value,
    super.modelValue,
    super.onChanged,
    super.required,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  }) : super.single();

  /// 多选组，支持空列表初值、数量限制和表单重置。
  const AndroidButtonGroup.multi({
    super.key,
    required super.items,
    super.values,
    super.modelValues,
    super.onValuesChanged,
    super.min,
    super.max,
    super.axis,
    super.block,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
  }) : super.multi();

  @override
  ButtonGroupItemStyleBuilder<T> get itemStyleBuilder => _style;

  @override
  ButtonGroupItemBuilder<T> get itemBuilder => _decorate;
}

typedef _Segment = ({Color ink, Color fill, Color disabled, Color border});

extension<T> on AndroidButtonGroup<T> {
  /// 外边保留完整描边，相邻共用边交给后一项的装饰层绘制。
  Style _style(BuildContext context, ButtonGroupItemState<T> state) {
    final theme = state.buttonTheme!;
    final vars = Div.of(context);
    final compact = state.item.child is IconData || state.item.child is Icon;
    final colors = context.useM3 ? _m3Segment(vars, state) : _m2Segment(vars, state);
    final ink = colors.ink;
    final disabledColor = colors.disabled;
    final side = BorderSide(borderWidth: theme.border?.borderTop.borderWidth ?? 1, borderColor: colors.border);
    final horizontal = axis == .horizontal;
    final direction = Directionality.of(context);
    final first = state.index == 0, last = state.index == items.length - 1;
    final top = horizontal || first;
    final bottom = horizontal || last;
    final left = !horizontal || (direction == .rtl ? last : first);
    final right = !horizontal || (direction == .rtl ? first : last);
    // 组裁剪只能限制波纹，不能把直线变成弧线。每个外角由同时拥有两条外边的项绘制。
    final radius = state.groupStyle?.borderRadius?.resolve(direction) ?? BorderRadius.zero;
    return Style(
      minWidth: block ? 0 : (compact ? 48 : 64),
      minHeight: theme.minHeight,
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      padding: .symmetric(horizontal: compact ? 0 : (block ? 4 : 16)),
      fontSize: theme.fontSize,
      fontWeight: .w500,
      iconSize:
          theme.iconSize ??
          (compact ? vars.getStyle(Tokens.iconButton)?.resolveEnvironment(context).iconSize ?? 24 : 16),
      // 大字自然换行，继承居中而不裁去操作名称。
      textAlign: .center,
      userSelect: .none,
      clipBehavior: .hardEdge,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: colors.fill,
      borderRadius: .only(
        topLeft: top && left ? radius.topLeft : Radius.zero,
        topRight: top && right ? radius.topRight : Radius.zero,
        bottomLeft: bottom && left ? radius.bottomLeft : Radius.zero,
        bottomRight: bottom && right ? radius.bottomRight : Radius.zero,
      ),
      border: .only(
        borderTop: top ? side : .none,
        borderBottom: bottom ? side : .none,
        borderLeft: left ? side : .none,
        borderRight: right ? side : .none,
      ),
      onFocusVisible: .new(outline: .new(outlineColor: ink, outlineWidth: 2, outlineOffset: -3)),
      onDisabled: .new(
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
        color: disabledColor,
        iconColor: disabledColor,
        vars: {Tokens.currentColor: disabledColor},
      ),
    );
  }

  /// 首项也保留同一层 Stack。重排或切换线宽时，只增减共用边，不重建波纹和内容。
  Widget _decorate(BuildContext context, ButtonGroupItemState<T> state, Div row) {
    final theme = state.buttonTheme!;
    return Stack(
      fit: .passthrough,
      children: [
        row.withRipple(),
        if (state.index > 0 && (theme.border?.borderTop.borderWidth ?? 1.0) > 0) _seam(context, state, theme),
      ],
    );
  }

  /// 共用边优先选中色，其次可用色，两侧都禁用时才用禁用色，矩形避免接缝斜角混色。
  Widget _seam(BuildContext context, ButtonGroupItemState<T> state, Style theme) {
    final width = (theme.border?.borderTop.borderWidth ?? 1.0);
    final active = !context.useM3 && (state.selected || state.isSelected(state.index - 1));
    final disabled = state.disabled && state.isDisabled(state.index - 1);
    final inset = active || state.disabled ? 0.0 : width;
    final vars = Div.of(context);
    final color = context.useM3 ? _m3Edge(vars, theme, disabled) : _m2Edge(vars, theme, disabled, active);
    final horizontal = axis == .horizontal;
    return PositionedDirectional(
      start: horizontal ? 0 : inset,
      end: horizontal ? null : inset,
      top: horizontal ? inset : 0,
      bottom: horizontal ? inset : null,
      width: horizontal ? width : null,
      height: horizontal ? null : width,
      child: IgnorePointer(
        child: Div(style: .new(bgColor: color)),
      ),
    );
  }
}
