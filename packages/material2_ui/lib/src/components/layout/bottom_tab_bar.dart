import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show BottomTabBar, BottomTabBarItem;

import '../../commons/ripple.dart';
import '../../commons/shadow.dart';

/// Material 2 底部导航栏。选中项由外部控制，安全区、焦点和语义由 [BottomTabBar] 处理。
class const M2BottomTabBar({
  super.key,
  required final int selectedIndex,
  required final List<BottomTabBarItem> children,
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: BottomTabBar(
        selectedIndex: selectedIndex,
        onChanged: onChanged,
        spacing: 1,
        style: Style(
          bgColor: theme.cardColor,
          boxShadow: M2Shadow.bottomTabBar,
        ).merge(theme.getStyle(Tokens.bottomTabBar)),
        itemStyle: .new(
          iconSize: 24,
          color: theme.textColor.withValues(alpha: .60),
          onSelected: .new(color: theme.primary),
          onDisabled: const .new(opacity: .36),
          onFocusVisible: .new(bgColor: theme.primary.withValues(alpha: .12)),
        ),
        labelStyle: const .new(
          fontSize: 12,
          maxLines: 1,
          softWrap: false,
          textOverflow: .ellipsis,
          fontWeight: .w500,
          onSelected: .new(fontWeight: .w700),
        ),
        itemBuilder: (item) =>
            item.withRipple(center: true, opacity: .16, color: item.selected ? item.style?.color : theme.textColor),
        children: children,
      ),
    );
  }
}
