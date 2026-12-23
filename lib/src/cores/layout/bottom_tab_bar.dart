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
});

/// 等宽排列的受控底部导航栏，内容位于底部安全区上方。
class const BottomTabBar({
  super.key,

  /// 栏的样式。默认行高 56，数值高度不含底部安全区。
  final Style? style,

  /// 各导航项的样式，支持 [Style.onSelected] 和 [Style.onDisabled]。
  final Style? itemStyle,

  /// 标签样式，与所在导航项共享选中和禁用状态。
  final Style? labelStyle,

  /// 装饰已配置好点击、键盘和语义的整项，例如为 [Div] 添加波纹。
  /// 不必重复绑定 [onChanged]，也不要在这里添加 [Expanded]。
  final Widget Function(Div item)? wrapItem,

  /// 当前选中项的下标，由调用方维护。
  required final int selectedIndex,

  /// 按阅读顺序排列的导航项。
  required final List<BottomTabBarItem> children,

  /// 点击或通过键盘激活可用项时，通知调用方切换页面。
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final base = const Style(height: 56).merge(style);
    return Card(
      style: base._withInset(context, MediaQuery.paddingOf(context).bottom),
      child: SafeArea(top: false, child: Builder(builder: _buildRow)),
    );
  }

  /// 在栏内读取主题色，让局部主色也能作用于选中项。
  Widget _buildRow(BuildContext context) {
    final primary = Div.of(context).primary;
    final effectiveItemStyle = Style(
      alignment: .center,
      userSelect: .none,
      onSelected: Style(color: primary, iconColor: primary),
      onDisabled: const Style(opacity: .36),
    ).merge(itemStyle);
    final effectiveLabelStyle = const Style(
      fontSize: 12,
      maxLines: 1,
      softWrap: false,
      textOverflow: .ellipsis,
    ).merge(labelStyle);
    return Row(
      crossAxisAlignment: .stretch,
      children: [
        for (final (index, item) in children.indexed)
          Expanded(child: _buildItem(index, item, effectiveItemStyle, effectiveLabelStyle)),
      ],
    );
  }

  Widget _buildItem(int index, BottomTabBarItem item, Style itemStyle, Style labelStyle) {
    final selected = index == selectedIndex;
    final icon = selected ? item.selectedIcon ?? item.icon : item.icon;
    void activate() => onChanged(index);

    final button = Div(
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
    return wrapItem?.call(button) ?? button;
  }
}
