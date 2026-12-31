import 'package:core_widgets/base_widgets.dart' show IconButtonState, TokenExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../command/index.dart' show WinTooltip;

/// Windows 工具栏图标按钮。热区随当前桌面控件密度变化，焦点框画在热区内。
class WinIconButtonState extends IconButtonState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    final ink = widget.type == null ? skin.ink : Div.of(context).getThemeColor(widget.type!);
    final highlight = Style(bgColor: skin.accent, color: skin.onAccent, iconColor: skin.onAccent);
    return Style(
      width: skin.controlHeight,
      height: skin.controlHeight,
      borderRadius: skin.edges.control,
      color: ink,
      iconColor: ink,
      cursor: SystemMouseCursors.basic,
      onFocusVisible: skin.innerFocus,
      onHover: skin.contrast ? highlight : .new(bgColor: skin.hotFill),
      onTap: skin.contrast
          ? .new(bgColor: skin.ink, color: skin.paper, iconColor: skin.paper)
          : .new(bgColor: skin.downFill, boxShadow: skin.aero ? skin.relief(pressed: true) : null),
      onDisabled: .new(color: skin.disabledInk, iconColor: skin.disabledInk),
    ).merge(base);
  }

  @override
  Widget buildTooltip(String message, Widget child) => WinTooltip(message: message, child: child);
}
