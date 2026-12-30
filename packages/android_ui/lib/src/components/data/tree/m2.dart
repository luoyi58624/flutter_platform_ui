part of 'index.dart';

abstract final class _SkinTree {
  static TreeStyle styleFor(BuildContext context, {double? height, TreeThemeData? themeData}) {
    final vars = Div.of(context);
    final theme = (vars.getVar<TreeThemeData>(Tokens.tree) ?? const TreeThemeData()).merge(themeData);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final ink = vars.currentColor;
    final accent = vars.primary;
    final muted = ink.withValues(alpha: .38);
    // 只在解析树预设时计算一次。以最浓的按下底色校正，悬停时文字不跳色。
    final pressed = accent.withValues(alpha: .20);
    final selected = AndroidContrast.readableInk(accent, Color.alphaBlend(pressed, vars.currentBgColor));
    return TreeStyle(
      height: height,
      rowHeight: scaler.scale(24) + 24,
      indent: theme.indent ?? 20,
      // 窄目录中要能区分相同前缀的项目文件，而不只露出两三个字母。
      labelReserve: scaler.scale(16) * 6,
      rowPadding: EdgeInsetsDirectional.only(start: 8, end: 16),
      // 整棵树只有一个键盘落点。不要给每个节点挂 onFocusVisible，避免 Tab 依次停在所有可见行。
      tree: .new(
        fontSize: 16,
        lineHeight: 1.5,
        iconSize: 24,
        iconColor: ink.withValues(alpha: .60),
        borderRadius: .circular(6),
        onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineColor: selected)),
      ),
      row: Style(
        color: ink,
        iconColor: ink.withValues(alpha: .60),
        textOverflow: .ellipsis,
        cursor: SystemMouseCursors.click,
        borderRadius: .circular(6),
        onDisabled: .new(color: muted, iconColor: muted, opacity: 1, cursor: SystemMouseCursors.forbidden),
        onSelected: Style(
          color: selected,
          iconColor: selected,
          fontWeight: .w500,
          bgColor: accent.withValues(alpha: .08),
        ).merge(AndroidRippleExt.feedback(accent, hoverOpacity: .12, pressOpacity: .20)),
      ).merge(AndroidRippleExt.feedback(ink, pressOpacity: .12)).merge(theme.rowStyle),
      expand: Style(
        width: 40,
        height: 40,
        iconSize: 20,
        color: ink.withValues(alpha: .60),
        borderRadius: .circular(20),
        onSelected: .new(color: selected),
        onDisabled: .new(color: muted),
      ).merge(AndroidRippleExt.feedback(ink, hoverOpacity: .06, pressOpacity: .12)),
    );
  }
}
