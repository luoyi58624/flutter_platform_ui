import 'package:core_widgets/base_widgets.dart' show Dropdown;

/// Material 2 下拉面板。两端均从目标矩形连接展开，基础 [Dropdown] 负责定位、焦点和生命周期。
///
/// 候选项可在 [builder] 中组合 M2Menu，选择后调用 Popup.of(context).close()。
/// 需要接管键盘的命令菜单请使用 M2PopupMenu。
class M2Dropdown extends Dropdown {
  const M2Dropdown({
    super.key,
    super.popupKey,
    super.triggers,
    super.placement,
    super.spacing,
    super.matchMinWidth,
    super.transition = const .connected(),
    super.onOpenChanged,
    super.popupBuilder,
    required super.builder,
    required super.child,
  });
}
