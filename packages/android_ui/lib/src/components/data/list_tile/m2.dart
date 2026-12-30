part of 'index.dart';

extension on AndroidListTile {
  Widget _buildM2(BuildContext context) {
    final group = ListGroup.maybeOf(context);
    final theme = Div.of(context);
    final grouped = theme.getStyle(Tokens.listTile, group?.itemStyle);
    final overrides = grouped?.merge(style) ?? style;
    final local = overrides?.resolveEnvironment(context, selected: selected, disabled: disabled);
    final menuSlot = local?.vars?[#_tileIconSlot] as Style?;
    final slot = menuSlot ?? AndroidListTile._slot;
    final interactive = onTap != null && !disabled;
    final colors = AndroidRowInk(
      backdrop: theme.currentBgColor,
      fill: local?.bgColor,
      foreground: local?.color ?? theme.currentColor,
      accent: selected ? theme.primary : null,
      adjustForeground: local?.color == null,
      interactive: interactive,
    );
    final accessory = leading is Widget || trailing is Widget;
    final metadata = trailing is String || trailing is num || trailing is Text;
    final surface = colors.style
        .merge(
          Style(
            // Row 总会占满可用宽度。明确尾注的百分比参照，避免宽松约束下错误地按外层页面限宽。
            width: metadata || trailing is Widget ? '100%' : null,
            minHeight: subtitle == null ? 56 : 72,
            // 菜单的单行热区与行尾按钮均为 48，不额外撑高；普通列表维持 56。
            padding: .symmetric(
              horizontal: AndroidListTile._inset,
              vertical: subtitle == null && accessory ? (menuSlot == null ? 4 : 0) : 8,
            ),
            fontSize: 16,
            fontWeight: selected ? .w500 : .w400,
            lineHeight: 1.5,
            letterSpacing: .15,
            iconSize: 24,
            cursor: interactive ? SystemMouseCursors.click : null,
            userSelect: interactive ? .none : null,
            transition: const [
              .fields({.bgColor, .color, .iconColor}, Duration(milliseconds: 150), Curves.easeOut),
            ],
          ),
        )
        .merge(overrides);
    final secondary = subtitle == null && !metadata ? null : (disabled ? colors.disabled : colors.supporting);
    return ListTile(
      style: surface,
      spacing: group?.spacing ?? AndroidListTile._inset,
      selected: selected,
      disabled: disabled,
      onTap: onTap,
      itemBuilder: onTap == null ? null : AndroidRowInk.ripple,
      leading: leading == null || group?.leadingWidth != null ? leading : Div(style: slot, child: leading),
      title: title,
      subtitle: subtitle == null
          ? null
          : Div(
              style: .new(fontSize: 14, fontWeight: .w400, lineHeight: 20 / 14, letterSpacing: .1, color: secondary),
              child: subtitle,
            ),
      trailing: _trailing(slot, metadata ? secondary : null),
    );
  }

  /// 尾部控件按自身大小命中；尾注统一在同一段落排版，让省略号也作用于嵌套文字。
  Object? _trailing(Style slot, Color? metadata) {
    if (trailing is IconData) return Div(style: slot, child: trailing);
    if (metadata == null) {
      // Row 会先用无界宽度测量非弹性子节点。给任意自定义尾件留半行，避免它挤掉标题。
      return trailing is Widget
          ? Div(
              style: const .new(maxWidth: '50%'),
              child: trailing,
            )
          : trailing;
    }
    return Text(
      trailing,
      style: .new(
        maxWidth: '32%',
        maxLines: 1,
        textOverflow: .ellipsis,
        textAlign: .end,
        fontSize: 12,
        fontWeight: .w400,
        lineHeight: 16 / 12,
        letterSpacing: .35,
        color: metadata,
      ),
    );
  }
}
