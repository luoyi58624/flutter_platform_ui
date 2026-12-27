import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart'
    show ButtonGroup, ButtonGroupItemBuilder, ButtonGroupItemState, ButtonGroupItemStyleBuilder;
import 'package:flutter/widgets.dart' show ColoredBox, IgnorePointer;

import '../../commons/ripple.dart';
import '../../theme.dart';
import 'button.dart';
import 'icon_button.dart';

/// Material 2 连续按钮组。模型、数量限制、键盘和焦点完全复用基础组。
///
/// 每项使用带唯一业务值的 ButtonGroupItem；多选以 values/modelValues 绑定列表。
class M2ButtonGroup<T> extends ButtonGroup<T> {
  /// 普通命令组，onPressed 定义各项动作。
  const M2ButtonGroup({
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
  const M2ButtonGroup.single({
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
  const M2ButtonGroup.multi({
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
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) => super.build(context));

  @override
  Style defaultStyle(BuildContext context) => Style(
    borderRadius: .circular(M2ButtonThemeData.of(context, style?.vars).rounded!),
    clipBehavior: .antiAlias,
  ).merge(Div.of(context).getVar<Style>(M2ButtonGroup));

  @override
  ButtonGroupItemStyleBuilder<T> get itemStyleBuilder => _style;

  @override
  ButtonGroupItemBuilder<T> get itemBuilder => _decorate;

  /// 外边保留完整描边，相邻共用边交给后一项的装饰层绘制。
  Style _style(BuildContext context, ButtonGroupItemState<T> state) {
    final theme = M2ButtonThemeData.of(context, style?.vars);
    final vars = Div.of(context);
    final compact = state.item.child is IconData || state.item.child is Icon;
    final ink = state.selected ? vars.primary : vars.currentColor;
    final disabledColor = vars.currentBgColor.deepen(theme.disabledColorScale!);
    final side = BorderSide(
      borderWidth: theme.borderWidth,
      borderColor: state.selected ? vars.primary : _outline(context, theme, state.disabled),
    );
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
      minHeight: block ? theme.blockHeight : theme.height,
      minWidth: block
          ? 0
          : compact
          ? 48
          : 64,
      padding: .symmetric(
        horizontal: compact
            ? 0
            : block
            ? 4
            : 16,
      ),
      fontSize: theme.fontSize,
      fontWeight: .w500,
      iconSize: compact ? vars.getVar<Style>(M2IconButton)?.resolveEnvironment(context).iconSize ?? 24 : theme.iconSize,
      // 文字由波纹层内部的 Div 排版；大字自然换行，继承居中而不裁去操作名称。
      textAlign: .center,
      userSelect: .none,
      clipBehavior: .hardEdge,
      cursor: SystemMouseCursors.click,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: state.selected ? vars.primary.withValues(alpha: .08) : Color(0x00000000),
      borderRadius: BorderRadius.only(
        topLeft: top && left ? radius.topLeft : Radius.zero,
        topRight: top && right ? radius.topRight : Radius.zero,
        bottomLeft: bottom && left ? radius.bottomLeft : Radius.zero,
        bottomRight: bottom && right ? radius.bottomRight : Radius.zero,
      ),
      border: Border.only(
        borderTop: top ? side : .none,
        borderBottom: bottom ? side : .none,
        borderLeft: left ? side : .none,
        borderRight: right ? side : .none,
      ),
      onHover: Style(bgColor: ink.withValues(alpha: state.selected ? .12 : .04)),
      onFocusVisible: Style(outline: Outline(outlineColor: ink, outlineWidth: 2, outlineOffset: -3)),
      onDisabled: Style(
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
        color: disabledColor,
        iconColor: disabledColor,
        vars: {Tokens.currentColor: disabledColor},
      ),
    );
  }

  Color _outline(BuildContext context, M2ButtonThemeData theme, bool disabled) => disabled
      ? Div.of(context).currentBgColor.deepen(theme.disabledBgColorScale!)
      : theme.borderColor ?? Div.of(context).currentColor;

  /// 首项也保留同一层 Stack。重排或切换线宽时，只增减共用边，不重建波纹和内容。
  Widget _decorate(BuildContext context, ButtonGroupItemState<T> state, Div row) {
    final theme = M2ButtonThemeData.of(context, style?.vars);
    return Stack(
      fit: .passthrough,
      children: [row.withRipple(), if (state.index > 0 && theme.borderWidth! > 0) _seam(context, state, theme)],
    );
  }

  /// 共用边优先选中色，其次可用色，两侧都禁用时才用禁用色，矩形避免接缝斜角混色。
  Widget _seam(BuildContext context, ButtonGroupItemState<T> state, M2ButtonThemeData theme) {
    final width = theme.borderWidth!;
    final active = state.selected || state.isSelected(state.index - 1);
    final disabled = state.disabled && state.isDisabled(state.index - 1);
    final inset = active || state.disabled ? 0.0 : width;
    final horizontal = axis == .horizontal;
    return PositionedDirectional(
      start: horizontal ? 0 : inset,
      end: horizontal ? null : inset,
      top: horizontal ? inset : 0,
      bottom: horizontal ? inset : null,
      width: horizontal ? width : null,
      height: horizontal ? null : width,
      child: IgnorePointer(
        child: ColoredBox(color: active ? Div.of(context).primary : _outline(context, theme, disabled)),
      ),
    );
  }
}
