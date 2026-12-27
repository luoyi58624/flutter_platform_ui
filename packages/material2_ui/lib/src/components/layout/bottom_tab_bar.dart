import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show BottomTabBar, BottomTabBarItem;

import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// Material 2 底部导航栏。选中项由外部控制，安全区、焦点和语义由 [BottomTabBar] 处理。
class M2BottomTabBar extends StatelessWidget {
  const M2BottomTabBar({super.key, required this.selectedIndex, required this.children, required this.onChanged});

  /// 当前选中项的下标；需与页面状态一起更新。
  final int selectedIndex;

  /// 用户通过点击、键盘或辅助技术激活可用项时触发。
  final ValueChanged<int> onChanged;

  /// 按阅读顺序排列的导航项，可分别设置选中图标或禁用。
  final List<BottomTabBarItem> children;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildBar);

  Widget _buildBar(BuildContext context) {
    final theme = Div.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: BottomTabBar(
        selectedIndex: selectedIndex,
        onChanged: onChanged,
        spacing: 1,
        style: Style(bgColor: theme.cardColor, boxShadow: M2Shadow.bottomTabBar),
        itemStyle: Style(
          iconSize: 24,
          color: theme.textColor.withValues(alpha: .60),
          onSelected: Style(color: theme.primary),
          onHover: Style(bgColor: theme.textColor.withValues(alpha: .04)),
          onFocusVisible: Style(bgColor: theme.primary.withValues(alpha: .12)),
        ),
        labelStyle: const Style(
          fontWeight: .w500,
          onSelected: Style(fontWeight: .w700),
        ),
        itemBuilder: (item) =>
            item.withRipple(center: true, opacity: .16, color: item.selected ? item.style?.color : theme.textColor),
        children: children,
      ),
    );
  }
}
