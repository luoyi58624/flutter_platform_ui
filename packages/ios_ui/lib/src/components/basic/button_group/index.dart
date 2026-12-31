import 'package:core_widgets/base_widgets.dart' show ButtonGroupState, TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../../skin/selection/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 横向单选组沿用 iOS 分段滑选。多选和竖排各自显示选中背景。
class IosButtonGroupState<D> extends ButtonGroupState<D> {
  bool get _sliding => widget.inheritTheme && widget.mode == .single && widget.axis == .horizontal;

  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final appearance = ControlSkin.of(context).liquid ? _ios26 : _ios18;
    return base.copyWith(
      padding: EdgeInsets.all(appearance.inset),
      borderRadius: BorderRadius.circular(appearance.radius),
      bgColor: Color(Div.of(context).isDark ? 0xff2c2c2e : 0xffefeff0),
    );
  }

  @override
  Style buildButtonStyle(int index) {
    final base = super.buildButtonStyle(index);
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final appearance = skin.liquid ? _ios26 : _ios18;
    final transition = skin.selectionTransition(context);
    return base.copyWith(
      minHeight: _sliding ? appearance.minHeight : base.minHeight,
      padding: base.padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      borderRadius: BorderRadius.circular(appearance.itemRadius),
      fontWeight: isSelected(index) ? FontWeight.w600 : base.fontWeight,
      color: vars.textColor,
      iconColor: vars.textColor,
      cursor: isDisabled(index) ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onTap: appearance.pressed(animated: transition != null),
      onSelected: _sliding ? null : Style(bgColor: vars.cardColor),
      onDisabled: const Style(opacity: .38),
      onFocusVisible: Style(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
      transition: transition,
    );
  }

  @override
  Widget buildButton(int index) {
    final button = super.buildButton(index);
    return _sliding && button is Div ? GlassSelection.item(button) : button;
  }

  @override
  Widget buildButtons() {
    final buttons = super.buildButtons();
    if (!_sliding) return buttons;
    return GlassSelection(skin: ControlSkin.of(context), followFinger: true, allowMouseDrag: true, child: buttons);
  }
}
