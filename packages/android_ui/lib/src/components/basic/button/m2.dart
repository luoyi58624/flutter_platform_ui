part of 'index.dart';

extension on AndroidButton {
  /// 加载中仍需识别进度。只调整圆环，不改变禁用文字、图标或普通按钮的热路径。
  ({Color ring, Color wave}) _loadingColors(BuildContext context, Style surface) {
    final custom = style?.resolveEnvironment(context, disabled: true).iconColor;
    final disabled = surface.resolveEnvironment(context, disabled: true);
    final bg = Color.alphaBlend(disabled.bgColor!, Div.of(context).currentBgColor);
    return AndroidContrast.loadingColors(disabled.iconColor!, bg, explicit: custom);
  }

  /// 组合 Material 2 的尺寸、变体与状态样式，布局模式由 Button 决定。
  Style _m2Surface(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<ButtonThemeData>(Tokens.button)!;
    final raised = variant == .base;
    final text = variant == .text;
    final outlined = variant == .outline;
    final filled = raised || variant == .flat;
    final type = this.type;
    final brand = type == null ? vars.currentColor : vars.getThemeColor(type);
    const transparent = Color(0x00000000);
    final fill = type == null ? theme.bgColor! : brand;
    final bgColor = style?.bgColor ?? (filled ? fill : transparent);
    final foreground = style?.color ?? (filled ? (bgColor.isDark ? vars.white : vars.black) : brand);

    final disabledBackground = theme.disabledBgColor;
    final disabledColor = theme.disabledColor;
    final disabledForeground = text ? disabledColor.withValues(alpha: .5) : disabledColor;

    final disabledStyle = Style(
      opacity: loading ? style?.opacity ?? 1 : 1,
      cursor: loading ? SystemMouseCursors.basic : SystemMouseCursors.forbidden,
      color: disabledForeground,
      iconColor: disabledForeground,
      vars: {Tokens.currentColor: disabledForeground},
      bgColor: text ? transparent : disabledBackground,
      // 空列表清除基础阴影，null 会保留基础样式。
      boxShadow: const [],
      border: outlined ? Border.all(borderWidth: theme.borderWidth, borderColor: disabledBackground) : null,
    );
    return Style(
      // 分离热区时由内层外观决定宽度；显式尺寸仍由调用方覆盖。
      width: minTapHeight != null && block ? '100%' : null,
      alignment: minTapHeight == null ? null : .center,
      widthFactor: minTapHeight != null && !block ? 1 : null,
      heightFactor: minTapHeight == null ? null : 1,
      clipBehavior: .antiAlias,
      minHeight: style?.height == null ? theme.heightFor(block: block) : null,
      minWidth: style?.width == null ? 64 : null,
      padding: const .symmetric(horizontal: 16),
      borderRadius: .circular(theme.rounded!),
      fontSize: theme.fontSize,
      fontWeight: .w500,
      iconSize: theme.iconSize ?? 16,
      userSelect: .none,
      boxShadow: raised ? AndroidShadow.button : const [],
      color: foreground,
      iconColor: foreground,
      vars: {Tokens.currentColor: foreground},
      bgColor: bgColor,
      border: outlined
          ? Border.all(borderWidth: theme.borderWidth, borderColor: theme.borderColor ?? foreground)
          : null,
      cursor: SystemMouseCursors.click,
      onHover: raised ? const .new(boxShadow: AndroidShadow.buttonHover) : null,
      onTap: raised ? const .new(boxShadow: AndroidShadow.buttonPressed) : null,
      onDisabled: disabledStyle,
      onFocusVisible: .new(
        boxShadow: raised ? AndroidShadow.buttonHover : null,
        outline: .new(outlineColor: filled ? brand : foreground, outlineWidth: 2, outlineOffset: 1),
      ),
      // 圆环出现时同步切换底色，避免明暗底色过渡中间帧与圆环同色。按压波纹独立淡出。
      transition: loading ? const [] : const [.all()],
    );
  }
}

/// 仅供 M2 内部使用。禁用色跟随按钮主题底色，不受所在卡片或单个按钮语义色影响。
extension AndroidButtonColors on ButtonThemeData {
  // 浅色 #eee 对应 #e0e0e0 / #a6a6a6，暗色 #414141 对应 #3b3b3b / #8a8a8a。
  Color get disabledBgColor => bgColor!.darken(bgColor!.isDark ? 10 : 6);
  Color get disabledColor => bgColor!.deepen(30.25, darkScale: 38.4);
}
