import 'package:core_widgets/cores.dart';

import 'popup_menu.dart' show MenuTransition;

import '../app/index.dart' show Components;

import 'package:core_widgets/flutter_widgets.dart';

/// 附着在输入框、选择器或按钮上的下拉面板，不管理选项和选中值。
///
/// 点击面板内的按钮不会自动关闭下拉，也不会打断输入。选中候选项后可在 [builder]
/// 内调用 `Popup.of(context).close()`，或通过 [popupKey] 关闭面板。
class const Dropdown({
  super.key,

  /// 通过 [PopupState.open]、[PopupState.close] 或 [PopupState.toggle] 控制面板。
  final GlobalKey<PopupState>? popupKey,

  /// 默认点击打开。由输入或聚焦事件手动打开时传空集合。
  final Set<PopupTrigger> triggers = const {.click},

  /// 默认在目标下方沿文字起始边对齐，空间不足时自动翻转。
  final PopupPlacement? placement,

  /// 沿展开方向与目标的间距，居中时忽略。
  final double spacing = 4,

  /// 面板默认不窄于目标，仍受可用空间限制。
  final bool matchMinWidth = true,

  /// 当前实例的过渡。
  final PopupTransition? transition = const MenuTransition(),

  /// 面板实际打开或关闭时通知。
  final ValueChanged<bool>? onOpenChanged,

  /// 自定义面板外壳，例如卡片。外壳只参与整体过渡，不参与内容过渡。
  final Widget Function(BuildContext context, Widget child)? popupBuilder,

  /// 打开时构建面板内容，默认不添加样式。长列表应提供滚动，避免覆盖输入框。
  required final WidgetBuilder builder,

  /// 触发控件，同时也是面板的定位目标。
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final position = placement ?? PopupPlacement.bottomLeading(context);
    return KeepFocusScope(
      child: Popup(
        key: popupKey,
        preventBack: true,
        triggers: triggers,
        dismissOn: const {.outsidePress, .escape},
        placement: position,
        offset: position.spacingOffset(spacing),
        matchMinWidth: matchMinWidth,
        // 短屏优先保留输入与清除的热区，候选可在较宽裕的一侧滚动。
        anchorPolicy: position == PopupPlacement.center || axisDirectionToAxis(position.side) == Axis.horizontal
            ? null
            : const (hideWhenClipped: true, sideWidthFloor: null, minPanelHeight: 0.0),
        transition: transition is MenuTransition ? Components.instance.dropdownTransition : transition,
        onOpenChanged: onOpenChanged,
        // 浮层不在触发器的命中路径上，需将整个外壳加入同一输入焦点区域。
        popupBuilder: (context, child) => TapRegion(
          groupId: KeepFocusScope.groupOf(context),
          behavior: .translucent,
          child: popupBuilder?.call(context, child) ?? child,
        ),
        builder: builder,
        child: child,
      ),
    );
  }
}
