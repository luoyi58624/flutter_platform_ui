part of 'button.dart';

const _defaultStyle = Style(
  minHeight: 36,
  padding: .symmetric(horizontal: 14, vertical: 8),
  alignment: .center,
  widthFactor: 1,
  heightFactor: 1,
  borderRadius: .all(.circular(7)),
  bgColor: .new(0xff2861dd),
  color: .new(0xffffffff),
  fontWeight: .w500,
  iconColor: .new(0xffffffff),
  iconSize: 18,
  cursor: SystemMouseCursors.click,
  userSelect: .none,
  onHover: .new(bgColor: .new(0xff2055c7)),
  onTap: .new(bgColor: .new(0xff1845a6)),
  onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
  onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
);

extension _ButtonStyle on ButtonElement {
  /// 预设只在未指定实例样式时读取，按钮自身的变量仍可传给后代。
  Style? get _preset {
    if (!widget.inheritTheme) return null;
    final theme = StyleContext(this).getVar<ButtonThemeData>(Tokens.button);
    if (theme == null) return null;
    return .new(
      minHeight: theme.heightFor(block: widget.block),
      borderRadius: theme.rounded == null ? null : .circular(theme.rounded!),
      fontSize: theme.fontSize,
      iconSize: theme.iconSize,
      bgColor: theme.bgColor,
      border: theme.border,
    );
  }
}
