import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTile;
import 'package:flutter/widgets.dart' as flutter show DefaultTextStyle, Text;

import '../../commons/row_ink.dart';
import '../../theme.dart';

/// 自定义菜单中的列表行沿用命令菜单的 24 图标槽和 48 最小行高，不影响普通列表和局部覆盖。
extension M2MenuTiles on StyleContext {
  Style get menuTileStyle => const Style(
    minHeight: 48,
    iconSize: 20,
    fontWeight: .w500,
    vars: {#_tileIconSlot: Style(minWidth: 24, alignment: .center, heightFactor: 1)},
  ).merge(getVar<Style>(M2ListTile));
}

/// Material 2 列表行。布局、键盘、读屏和内嵌控件的点击由 [ListTile] 处理。
class const M2ListTile({
  super.key,

  /// 行标题，支持文字和自定义组件。
  required final Object title,

  /// 补充说明。提供时按双行的最小高度布局，长文本可继续撑高。
  final Object? subtitle,

  /// 起始侧的图标或组件。默认给图标和头像留 40 的空间，较宽的自定义内容按实际宽度排布。
  final Object? leading,

  /// 结束侧的图标、控件或简短信息。字符串按辅助信息排版，省略时不添加导航箭头。
  final Object? trailing,

  /// 由外部维护的选中状态。
  final bool selected = false,

  /// 禁用整行及其内部控件。
  final bool disabled = false,

  /// 点击、键盘和读屏激活整行时调用。未设置时不添加行波纹。
  final EventHandler<TapEventDetails>? onTap,

  /// 局部样式，优先于祖先以 [M2ListTile] 为键提供的行样式。
  final Style? style,
}) extends StatelessWidget {
  static const _inset = 16.0;
  static const _leading = 40.0;
  static const _slot = Style(minWidth: _leading, alignment: .center, heightFactor: 1);

  /// 使用默认间距、带前缀的行的标题起边，可用于分隔线缩进。无前缀的行仍从 16 开始。
  static const titleInset = _inset + _leading + _inset;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildTile);

  Widget _buildTile(BuildContext context) {
    final group = ListGroup.maybeOf(context);
    final theme = Div.of(context);
    final inherited = theme.getVar<Style>(M2ListTile);
    final grouped = inherited?.merge(group?.itemStyle) ?? group?.itemStyle;
    final overrides = grouped?.merge(style) ?? style;
    final local = overrides?.resolveEnvironment(context, selected: selected, disabled: disabled);
    final menuSlot = local?.vars?[#_tileIconSlot] as Style?;
    final slot = menuSlot ?? _slot;
    final interactive = onTap != null && !disabled;
    final colors = M2RowInk(
      backdrop: theme.currentBgColor,
      fill: local?.bgColor,
      foreground: local?.color ?? theme.currentColor,
      accent: selected ? theme.primary : null,
      adjustForeground: local?.color == null,
      interactive: interactive,
    );
    final accessory = leading is Widget || trailing is Widget;
    final metadata = trailing is String || trailing is num || trailing is flutter.Text || trailing is Text;
    final surface = colors.style
        .merge(
          Style(
            // Row 总会占满可用宽度。明确尾注的百分比参照，避免宽松约束下错误地按外层页面限宽。
            width: metadata ? '100%' : null,
            minHeight: subtitle == null ? 56 : 72,
            // 菜单的单行热区与行尾按钮均为 48，不额外撑高；普通列表维持 56。
            padding: .symmetric(
              horizontal: _inset,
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
      spacing: group?.spacing ?? _inset,
      selected: selected,
      disabled: disabled,
      onTap: onTap,
      itemBuilder: onTap == null ? null : M2RowInk.ripple,
      leading: leading == null || group?.leadingWidth != null ? leading : Div(style: slot, child: leading),
      title: _label(title),
      subtitle: subtitle == null
          ? null
          : Div(
              style: .new(fontSize: 14, fontWeight: .w400, lineHeight: 20 / 14, letterSpacing: .1, color: secondary),
              child: _label(subtitle!),
            ),
      trailing: _trailing(slot, metadata ? secondary : null),
    );
  }

  /// 尾部控件按自身大小命中；只有短文本限制列宽，避免挤掉标题。
  Object? _trailing(Style slot, Color? metadata) {
    if (trailing is IconData) return Div(style: slot, child: trailing);
    if (metadata == null) return trailing;
    return Div(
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
      child: _label(trailing!, singleLine: true),
    );
  }

  /// Flutter Text 不直接读取 Div 的级联颜色。只为该类槽位建立桥接，普通字符串仍直接绘制。
  static Object _label(Object value, {bool singleLine = false}) => value is flutter.Text
      ? Builder(
          builder: (context) => flutter.DefaultTextStyle.merge(
            style: Div.of(context).textStyle,
            textAlign: singleLine ? .end : null,
            maxLines: singleLine ? 1 : null,
            overflow: singleLine ? .ellipsis : null,
            child: value,
          ),
        )
      : value;
}
