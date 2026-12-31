import 'package:core_widgets/base_widgets.dart' show ButtonGroupState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

/// Windows 按钮组使用当前桌面控件的密度、强调色和键盘焦点框。
class WinButtonGroupState<D> extends ButtonGroupState<D> {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    return base.copyWith(
      border: Border.all(
        borderWidth: themeData.borderWidth,
        borderColor: skin.contrast ? skin.edge : themeData.borderColor,
      ),
    );
  }

  @override
  Style buildButtonStyle(int index) {
    final base = super.buildButtonStyle(index);
    final skin = ControlSkin.of(context);
    final highlight = Style(bgColor: skin.accent, color: skin.onAccent, iconColor: skin.onAccent);
    final line = style.border?.borderTop ?? BorderSide.none;
    final horizontal = widget.axis == .horizontal;
    final rtl = Directionality.of(context) == .rtl;
    return base.copyWith(
      cursor: SystemMouseCursors.basic,
      color: skin.controlInk,
      iconColor: skin.controlInk,
      bgColor: skin.contrast || themeData.bgColor!.a == 0 ? skin.paper : base.bgColor,
      border:
          base.border ??
          (index == 0
              ? null
              : Border.only(
                  borderTop: horizontal ? .none : line,
                  borderLeft: horizontal && !rtl ? line : .none,
                  borderRight: horizontal && rtl ? line : .none,
                )),
      onSelected: highlight,
      onHover: skin.contrast ? highlight : Style(bgColor: skin.hotFill, color: skin.ink, iconColor: skin.ink),
      onTap: Style(
        bgColor: skin.downFill,
        color: skin.ink,
        iconColor: skin.ink,
        boxShadow: skin.aero ? skin.relief(pressed: true) : null,
      ),
      onDisabled: Style(color: skin.disabledInk, iconColor: skin.disabledInk),
      onFocusVisible: skin.innerFocus,
    );
  }
}
