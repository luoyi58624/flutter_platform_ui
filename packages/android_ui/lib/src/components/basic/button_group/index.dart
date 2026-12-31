import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ButtonGroupState;

import '../../../commons/ripple/index.dart';
import '../button/index.dart';

part 'm2.dart';
part 'm3.dart';

typedef _Segment = ({Color ink, Color fill, Color disabled, Color border});

/// Material 连续按钮。两种版本共用排列和波纹，配色由各自的版本文件提供。
class AndroidButtonGroupState<D> extends ButtonGroupState<D> {
  @override
  Style buildButtonStyle(int index) {
    final base = super.buildButtonStyle(index);
    final vars = Div.of(context);
    final label = widget.children[index].label;
    final compact = label is IconData || label is Icon || label is Div && label.child is IconData;
    final colors = context.useM3 ? _m3Segment(vars, index) : _m2Segment(vars, index);
    final ink = colors.ink;
    final disabledColor = colors.disabled;
    final side = BorderSide(borderWidth: themeData.borderWidth, borderColor: colors.border);
    final horizontal = widget.axis == .horizontal;
    final direction = Directionality.of(context);
    final first = index == 0, last = index == widget.children.length - 1;
    final top = horizontal || first;
    final bottom = horizontal || last;
    final left = !horizontal || (direction == .rtl ? last : first);
    final right = !horizontal || (direction == .rtl ? first : last);
    // 组裁剪只能限制波纹，不能把直线变成弧线。每个外角由同时拥有两条外边的项绘制。
    final radius = style.borderRadius?.resolve(direction) ?? BorderRadius.zero;
    return base.copyWith(
      minWidth: compact && !widget.block ? 48 : base.minWidth,
      padding: compact ? EdgeInsets.zero : (widget.block ? const EdgeInsets.symmetric(horizontal: 4) : base.padding),
      onSelected: null,
      // 大字自然换行，继承居中而不裁去操作名称。
      textAlign: TextAlign.center,
      clipBehavior: Clip.hardEdge,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink},
      bgColor: colors.fill,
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
      onFocusVisible: Style(outline: .new(outlineColor: ink, outlineWidth: 2, outlineOffset: -3)),
      onDisabled: Style(
        opacity: 1,
        cursor: SystemMouseCursors.forbidden,
        color: disabledColor,
        iconColor: disabledColor,
        vars: {Tokens.currentColor: disabledColor},
      ),
    );
  }

  /// 首项也保留同一层 Stack。重排或切换线宽时，只增减共用边，不重建波纹和内容。
  @override
  Widget buildButton(int index) {
    final button = super.buildButton(index);
    if (!widget.inheritTheme || button is! Div) return button;
    return Stack(
      fit: .passthrough,
      children: [button.withRipple(), if (index > 0 && themeData.borderWidth! > 0) _seam(index)],
    );
  }

  /// 共用边优先选中色，其次可用色，两侧都禁用时才用禁用色，矩形避免接缝斜角混色。
  Widget _seam(int index) {
    final width = themeData.borderWidth!;
    final active = !context.useM3 && (isSelected(index) || isSelected(index - 1));
    final disabled = isDisabled(index) && isDisabled(index - 1);
    final inset = active || isDisabled(index) ? 0.0 : width;
    final vars = Div.of(context);
    final color = context.useM3 ? _m3Edge(vars, disabled) : _m2Edge(vars, disabled, active);
    final horizontal = widget.axis == .horizontal;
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
