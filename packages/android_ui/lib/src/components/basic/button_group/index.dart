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
      border: Border.all(borderWidth: themeData.borderWidth, borderColor: colors.border),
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

  /// 只挂波纹；共用边在整组内容绘制后由基础 Render 画一次。
  @override
  Widget buildButton(int index) {
    final button = super.buildButton(index);
    return widget.itemBuilder == null && button is Div ? button.withRipple() : button;
  }
}
