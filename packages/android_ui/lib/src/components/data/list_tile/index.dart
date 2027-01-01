import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTileState;

import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

/// 自定义菜单中的列表行沿用命令菜单的 24 图标槽和 48 最小行高，不影响普通列表和局部覆盖。
extension AndroidMenuTiles on StyleContext {
  Style get menuTileStyle => const Style(
    minHeight: 48,
    iconSize: 20,
    fontWeight: .w500,
    vars: {#_tileIconSlot: Style(minWidth: 24, alignment: .center, heightFactor: 1)},
  ).merge(getStyle(Tokens.listTile));
}

/// Material 列表行只处理图标槽、文字层次、配色和波纹。
class AndroidListTileState extends ListTileState {
  static const _slot = Style(minWidth: 40, alignment: .center, heightFactor: 1);

  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final overrides = style;
    final leading = widget.leading;
    final trailing = widget.trailing;
    final subtitle = widget.subtitle;
    final selected = widget.selected;
    final disabled = widget.disabled;
    final local = overrides?.resolveEnvironment(context, selected: selected, disabled: disabled);
    final menuSlot = local?.vars?[#_tileIconSlot] as Style?;
    final slot = menuSlot ?? _slot;
    final interactive = widget.onTap != null && !disabled;
    final m3 = context.useM3;
    final colors = m3 ? _m3Colors(theme, local, interactive) : _m2Colors(theme, local, interactive);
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
              horizontal: 16,
              vertical: subtitle == null && accessory ? (menuSlot == null ? 4 : 0) : 8,
            ),
            fontSize: 16,
            fontWeight: selected ? .w500 : .w400,
            lineHeight: 1.5,
            letterSpacing: m3 ? .5 : .15,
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
    return buildListTile(
      style: surface,
      spacing: 16,
      itemBuilder: interactive ? AndroidRowInk.ripple : null,
      leading: leading == null || (widget.leadingWidth ?? ListGroup.maybeOf(context)?.leadingWidth) != null
          ? leading
          : Div(style: slot, child: leading),
      subtitle: subtitle == null
          ? null
          : Div(
              style: .new(
                fontSize: 14,
                fontWeight: .w400,
                lineHeight: 20 / 14,
                letterSpacing: m3 ? .25 : .1,
                color: secondary,
              ),
              child: subtitle,
            ),
      trailing: _trailing(slot, metadata ? secondary : null),
    );
  }

  /// 尾部控件按自身大小命中；尾注统一在同一段落排版，让省略号也作用于嵌套文字。
  Object? _trailing(Style slot, Color? metadata) {
    final trailing = widget.trailing;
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
