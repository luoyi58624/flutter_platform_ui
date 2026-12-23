part of 'index.dart';

/// 底部导航项，可为选中状态指定独立图标。
class const BottomTabBarItem({
  /// 默认图标，可直接传入 [IconData] 或自定义组件。传 null 时不占位。
  required final Object? icon,

  /// 标签，支持文字、富文本或自定义组件。传 null 时不占位。
  required final Object? label,

  /// 选中时替换默认图标，未指定时沿用 [icon]。
  final Object? selectedIcon,

  /// 是否允许点击。
  final bool enabled = true,
}) {
  /// 导航项的 [Style]，支持 [Style.onSelected] 和 [Style.onDisabled]。
  static const $style = '--el-bottom-tabbar-item-style';

  /// 标签的 [Style]，与导航项共享选中和禁用状态。
  static const $labelStyle = '--el-bottom-tabbar-item-label-style';
}

/// 等宽排列的受控底部导航栏，内容位于底部安全区上方。
class const BottomTabBar({
  super.key,

  /// 栏的样式。默认行高 56，数值高度不含底部安全区。
  final Style? style,

  /// 当前选中项的下标，由调用方维护。
  required final int selectedIndex,

  /// 按阅读顺序排列的导航项。
  required final List<BottomTabBarItem> children,

  /// 点击或通过键盘激活可用项时，通知调用方切换页面。
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  /// 在祖先的 [Style.vars] 中设置底栏样式，实例的 [style] 优先。
  static const $style = '--el-bottom-tabbar-style';

  @override
  Widget build(BuildContext context) {
    final theme = StyleContextAccess.read(context);
    final base = const Style(height: 56).merge(theme.getVar<Style>($style)).merge(style);
    return Card(
      style: base._withInset(context, MediaQuery.paddingOf(context).bottom),
      child: SafeArea(top: false, child: Builder(builder: _buildRow)),
    );
  }

  /// 在栏内读取变量，让局部 style.vars 也能覆盖导航项和标签的样式。
  Widget _buildRow(BuildContext context) {
    final theme = Div.of(context);
    final primary = theme.primary;
    final itemStyle = Style(
      alignment: .center,
      userSelect: .none,
      onSelected: Style(color: primary, iconColor: primary),
      onDisabled: const Style(opacity: .36),
    ).merge(theme.getVar<Style>(BottomTabBarItem.$style));
    final labelStyle = const Style(
      fontSize: 12,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
    ).merge(theme.getVar<Style>(BottomTabBarItem.$labelStyle));
    return Row(
      crossAxisAlignment: .stretch,
      children: [
        for (final (index, item) in children.indexed) Expanded(child: _buildItem(index, item, itemStyle, labelStyle)),
      ],
    );
  }

  Widget _buildItem(int index, BottomTabBarItem item, Style itemStyle, Style labelStyle) {
    final selected = index == selectedIndex;
    final icon = selected ? item.selectedIcon ?? item.icon : item.icon;
    void activate() => onChanged(index);

    return Div(
      style: itemStyle,
      selected: selected,
      disabled: !item.enabled,
      event: item.enabled ? Button.wrapEvent(onTap: (_) => activate()) : null,
      semantics: Semantics(
        container: true,
        mergeDescendants: true,
        button: true,
        selected: selected,
        enabled: item.enabled,
        onTap: item.enabled ? activate : null,
      ),
      child: Column(
        mainAxisSize: .min,
        spacing: 2,
        children: [
          if (icon != null) Div(child: icon),
          if (item.label != null)
            Div(style: labelStyle, selected: selected, disabled: !item.enabled, child: item.label),
        ],
      ),
    );
  }
}
