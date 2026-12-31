part of 'index.dart';

extension on AndroidBottomTabBar {
  Widget _buildM2(BuildContext context) {
    final theme = Div.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: BottomTabBar(
        selectedIndex: selectedIndex,
        onChanged: onChanged,
        spacing: 1,
        style: Style(
          bgColor: theme.cardColor,
          boxShadow: AndroidShadow.bottomTabBar,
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
