import 'package:core_widgets/base_widgets.dart' show Dropdown;
import 'package:material2_ui/src/core.dart';

/// Material 2 下拉面板。两端均从目标矩形连接展开，基础 [Dropdown] 负责定位、焦点和生命周期。
///
/// 候选项可在 [builder] 中组合 M2Menu，选择后调用 Popup.of(context).close()。
/// 需要接管键盘的命令菜单请使用 M2PopupMenu。
class const M2Dropdown({
  super.key,

  /// 手动控制下拉面板。仅需代码控制时将 [triggers] 设为空。
  final GlobalKey<PopupState>? popupKey,
  final Set<PopupTrigger> triggers = const {.click},

  /// 省略时根据阅读方向在目标下方对齐起始边。
  final PopupPlacement? placement,
  final double spacing = 4,

  /// 默认至少与目标等宽，面板仍会避让视口。
  final bool matchMinWidth = true,

  /// 传 null 关闭动效，面板立即显示和隐藏。
  final PopupTransition? transition = const PopupTransition.connected(),
  final ValueChanged<bool>? onOpenChanged,

  /// 自定义面板外壳，装饰区也保留输入焦点。
  final Widget Function(BuildContext context, Widget child)? popupBuilder,
  required final WidgetBuilder builder,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Dropdown(
    popupKey: popupKey,
    triggers: triggers,
    placement: placement,
    spacing: spacing,
    matchMinWidth: matchMinWidth,
    transition: transition,
    onOpenChanged: onOpenChanged,
    popupBuilder: popupBuilder,
    builder: builder,
    child: child,
  );
}
