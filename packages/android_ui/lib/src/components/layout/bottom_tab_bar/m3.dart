part of 'index.dart';

extension on AndroidBottomTabBar {
  /// 指示器只包住图标。整项仍由 BottomTabBar 处理键盘、禁用、读屏与安全区。
  Widget _buildM3(BuildContext context) {
    final vars = Div.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: BottomTabBar(
        selectedIndex: selectedIndex,
        onChanged: onChanged,
        style: vars.getStyle(Tokens.bottomTabBar),
        spacing: 4,
        itemStyle: .new(
          iconSize: 24,
          color: vars.iconColor,
          onSelected: .new(color: vars.textColor, iconColor: vars.onSecondaryContainer),
          onDisabled: const .new(opacity: .38),
          onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -3)),
        ),
        labelStyle: const .new(
          fontSize: 12,
          fontWeight: .w500,
          lineHeight: 16 / 12,
          letterSpacing: .5,
          maxLines: 1,
          softWrap: false,
          textOverflow: .ellipsis,
        ),
        itemBuilder: (item) => item.withRipple(center: true, color: vars.iconColor),
        children: [for (final (index, item) in children.indexed) _destination(vars, item, selectedIndex == index)],
      ),
    );
  }

  BottomTabBarItem _destination(StyleContext vars, BottomTabBarItem item, bool selected) {
    final glyph = selected ? item.selectedIcon ?? item.icon : item.icon;
    final pill = Style(
      height: 32,
      width: 64,
      alignment: .center,
      borderRadius: .circular(16),
      bgColor: selected ? vars.secondaryContainer : vars.secondaryContainer.withValues(alpha: 0),
      transition: const [
        .fields({.bgColor}, .new(milliseconds: 200), Curves.easeOut),
      ],
    );
    return BottomTabBarItem(
      enabled: item.enabled,
      icon: glyph == null ? null : Div(style: pill, child: glyph),
      label: glyph == null && item.label != null ? Div(style: pill, child: item.label) : item.label,
    );
  }
}
