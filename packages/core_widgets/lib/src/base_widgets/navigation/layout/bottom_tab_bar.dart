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

/// 等宽排列的受控底部导航栏，在安全区内按整行裁剪，允许反馈跨越相邻导航项。
class const BottomTabBar({
  super.key,

  /// 栏的样式。默认行高 56，数值高度不含底部安全区。
  final Style? style,

  /// 各导航项的样式，支持 [Style.onSelected] 和 [Style.onDisabled]。图标未指定颜色时跟随文字色。
  final Style? itemStyle,

  /// 标签样式，与所在导航项共享选中和禁用状态。
  final Style? labelStyle,

  /// 图标与标签之间的垂直间距。
  final double spacing = 2,

  /// 装饰已配置好交互和语义的整项，例如为 [Div] 添加波纹。
  /// [Div.style] 已合并当前环境、选中和禁用样式，无需重新绑定 [onChanged]。
  final Widget Function(Div item)? itemBuilder,

  /// 当前选中项的下标，由调用方维护。
  required final int selectedIndex,

  /// 按阅读顺序排列的导航项。
  required final List<BottomTabBarItem> children,

  /// 点击或通过键盘激活可用项时，通知调用方切换页面。
  required final ValueChanged<int> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final Style surface =
        style ??
        StyleContext(context).getStyle(Tokens.bottomTabBar) ??
        const .new(height: 56, bgColor: .new(0xffffffff), color: .new(0xff1b2738));
    final base = surface.height == null ? surface.copyWith(height: 56) : surface;
    return Card(
      inheritTheme: false,
      style: base._withInset(context, MediaQuery.paddingOf(context).bottom),
      child: SafeArea(top: false, child: Builder(builder: _buildRow)),
    );
  }

  /// 选中外观由 itemStyle.onSelected 提供。
  Widget _buildRow(BuildContext context) {
    final Style effectiveItemStyle =
        itemStyle ??
        const .new(
          onSelected: .new(color: .new(0xff2861dd), bgColor: .new(0xfff4f7fc)),
          onFocusVisible: .new(bgColor: .new(0xffdce8ff)),
          onDisabled: .new(opacity: .36),
        );
    final Style effectiveLabelStyle =
        labelStyle ?? const .new(fontSize: 12, maxLines: 1, softWrap: false, textOverflow: .ellipsis);
    return Div(
      style: const Style(clipBehavior: .hardEdge),
      child: Row(
        crossAxisAlignment: .stretch,
        children: [
          for (final (index, item) in children.indexed)
            Expanded(child: _buildItem(context, index, item, effectiveItemStyle, effectiveLabelStyle)),
        ],
      ),
    );
  }

  Widget _buildItem(BuildContext context, int index, BottomTabBarItem item, Style itemStyle, Style labelStyle) {
    final selected = index == selectedIndex;
    final icon = selected ? item.selectedIcon ?? item.icon : item.icon;
    final style = itemStyle.resolveEnvironment(context, selected: selected, disabled: !item.enabled);
    void activate() => onChanged(index);

    final button = Div(
      // 居中和跨项绘制由栏负责，图标默认跟随当前项的文字色。
      style: style.copyWith(
        alignment: style.alignment ?? Alignment.center,
        userSelect: style.userSelect ?? UserSelect.none,
        clipBehavior: style.clipBehavior ?? Clip.none,
        iconColor: style.iconColor ?? style.color,
      ),
      selected: selected,
      disabled: !item.enabled,
      event: item.enabled
          ? Button.wrapEvent(
              onTap: (event) {
                if (!event.defaultPrevented) activate();
              },
            )
          : null,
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
        spacing: spacing,
        children: [
          if (icon != null) Div(child: icon),
          if (item.label != null)
            Div(style: labelStyle, selected: selected, disabled: !item.enabled, child: item.label),
        ],
      ),
    );
    return itemBuilder?.call(button) ?? button;
  }
}
