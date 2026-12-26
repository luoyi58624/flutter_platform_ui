import 'package:core_widgets/base_widgets.dart' as base show Dropdown;
import 'package:core_widgets/cores.dart' show PopupTransition;
import 'package:core_widgets/extensions.dart' show TargetPlatformExt;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

/// 锚定下拉面板。桌面默认立即显示，触屏从目标展开；仅改变过渡，不接管焦点。
class Dropdown extends base.Dropdown {
  Dropdown({
    super.key,
    super.popupKey,
    super.triggers,
    super.placement,
    super.spacing,
    super.matchMinWidth,
    PopupTransition? transition,
    super.onOpenChanged,
    super.popupBuilder,
    required super.builder,
    required super.child,
  }) : super(transition: transition ?? (defaultTargetPlatform.isDesktop ? null : const PopupTransition.connected()));
}
