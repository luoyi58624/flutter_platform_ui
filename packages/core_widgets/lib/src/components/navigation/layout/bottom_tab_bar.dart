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
  final double? spacing,

  /// 当前选中项的下标，由调用方维护。
  required final int selectedIndex,

  /// 按阅读顺序排列的导航项。
  required final List<BottomTabBarItem> children,

  /// 点击或通过键盘激活可用项时，通知调用方切换页面。
  required final ValueChanged<int> onChanged,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  BottomTabBarState createState() => Components.instance.createBottomTabBarState();
}

/// 底栏共享等分布局、安全区、禁用语义和激活动作。平台只装饰同一个交互节点。
class BottomTabBarState extends State<BottomTabBar> {
  /// 合并容器、项目和文字时保持三个槽相互独立。
  @override
  Widget build(BuildContext context) => buildBar(
    style: StyleContext(context).getStyle(Tokens.bottomTabBar, widget.style) ?? _defaultBottomTabBarStyle,
    itemStyle: _defaultBottomTabItemStyle,
    labelStyle: _defaultBottomTabLabelStyle,
  );

  /// 给已绑定交互的整项附加反馈，不接管激活。
  @protected
  Widget buildItem(Div item) => item;

  /// 允许平台替换图标的外层装饰，选中、禁用和读屏仍由底栏处理。
  @protected
  BottomTabBarItem itemAt(int index) => widget.children[index];

  /// 数值栏高不包含底部安全区。浮动外壳可先消费安全区再放入本栏。
  @protected
  Widget buildBar({required Style style, required Style itemStyle, required Style labelStyle, double spacing = 2}) {
    final item = widget.itemStyle ?? itemStyle;
    final label = widget.labelStyle ?? labelStyle;
    final gap = widget.spacing ?? spacing;
    final surface = style.height == null ? style.copyWith(height: _defaultBottomTabBarStyle.height) : style;
    return Div(
      semantics: const .new(container: true, explicitChildNodes: true),
      style: surface._withInset(context, MediaQuery.paddingOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Div(
          style: const .new(clipBehavior: .hardEdge),
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                Expanded(child: buildItem(_button(index, item, label, gap))),
            ],
          ),
        ),
      ),
    );
  }

  Div _button(int index, Style itemStyle, Style labelStyle, double spacing) {
    final item = itemAt(index);
    final selected = index == widget.selectedIndex;
    final icon = selected ? item.selectedIcon ?? item.icon : item.icon;
    final style = itemStyle.resolveEnvironment(context, selected: selected, disabled: !item.enabled);
    void activate() {
      if (mounted && index < widget.children.length && widget.children[index].enabled) widget.onChanged(index);
    }

    return .new(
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
      semantics: .new(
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
  }
}
