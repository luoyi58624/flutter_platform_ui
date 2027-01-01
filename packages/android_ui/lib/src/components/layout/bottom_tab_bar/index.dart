import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show BottomTabBarState, BottomTabBarItem;

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

/// M2 和 M3 共用整项波纹，M3 另在图标（或唯一的文字）背后绘制胶囊。
class AndroidBottomTabBarState extends BottomTabBarState {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final surface = vars.getStyle(Tokens.bottomTabBar, widget.style);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: buildBar(
        style: m3 ? surface! : Style(bgColor: vars.cardColor, boxShadow: AndroidShadow.bottomTabBar).merge(surface),
        spacing: m3 ? 4 : 1,
        itemStyle: .new(
          iconSize: 24,
          color: m3 ? vars.iconColor : vars.textColor.withValues(alpha: .60),
          onSelected: m3
              ? .new(color: vars.textColor, iconColor: vars.onSecondaryContainer)
              : .new(color: vars.primary),
          onDisabled: .new(opacity: m3 ? .38 : .36),
          onFocusVisible: m3
              ? .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -3))
              : .new(bgColor: vars.primary.withValues(alpha: .12)),
        ),
        labelStyle: .new(
          fontSize: 12,
          fontWeight: .w500,
          lineHeight: m3 ? 16 / 12 : null,
          letterSpacing: m3 ? .5 : null,
          maxLines: 1,
          softWrap: false,
          textOverflow: .ellipsis,
          onSelected: m3 ? null : const .new(fontWeight: .w700),
        ),
      ),
    );
  }

  @override
  Widget buildItem(Div item) {
    final vars = Div.of(context);
    return context.useM3
        ? item.withRipple(center: true, color: vars.iconColor)
        : item.withRipple(center: true, opacity: .16, color: item.selected ? item.style?.color : vars.textColor);
  }

  @override
  BottomTabBarItem itemAt(int index) {
    final item = super.itemAt(index);
    if (!context.useM3) return item;
    final vars = Div.of(context);
    final selected = widget.selectedIndex == index;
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
    return .new(
      enabled: item.enabled,
      icon: glyph == null ? null : Div(style: pill, child: glyph),
      label: glyph == null && item.label != null ? Div(style: pill, child: item.label) : item.label,
    );
  }
}
