import 'package:base_ui/base_ui.dart' as base show Dropdown, PopupTransition;
import 'package:core_widgets/core_widgets.dart' show PlatformFamily;

/// 锚定下拉面板。桌面默认立即显示，触屏从目标展开；仅改变过渡，不接管焦点。
class Dropdown extends base.Dropdown {
  Dropdown({
    super.key,
    super.popupKey,
    super.triggers,
    super.placement,
    super.spacing,
    super.matchMinWidth,
    base.PopupTransition? transition,
    super.onOpenChanged,
    super.popupBuilder,
    required super.builder,
    required super.child,
  }) : super(
         transition: transition ?? (PlatformFamily.current == .desktop ? null : const base.PopupTransition.connected()),
       );
}
