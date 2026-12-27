import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ListGroup, ListTile;

import '../../commons/ripple.dart';
import '../../theme.dart';

/// Material 2 列表行。布局、键盘、读屏和内嵌控件的点击由 [ListTile] 处理。
class const M2ListTile({
  super.key,

  /// 行标题，支持文字和自定义组件。
  required final Object title,

  /// 补充说明。提供时按双行的最小高度布局，长文本可继续撑高。
  final Object? subtitle,

  /// 起始侧的图标或组件。
  final Object? leading,

  /// 结束侧的图标或控件，省略时不添加导航箭头。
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
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildTile);

  Widget _buildTile(BuildContext context) {
    final group = ListGroup.maybeOf(context);
    final theme = Div.of(context);
    final ink = selected ? theme.primary : theme.currentColor;
    final muted = theme.currentColor.withValues(alpha: .38);
    final alpha = selected ? (theme.isDark ? .16 : .08) : 0.0;
    final interactive = onTap != null;
    final surface = Style(
      vars: const {Tokens.removeHitPadding: true},
      minHeight: subtitle == null ? 56 : 72,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      fontSize: 16,
      lineHeight: 1.5,
      iconSize: 24,
      color: ink,
      iconColor: selected ? ink : ink.withValues(alpha: .60),
      bgColor: selected ? ink.withValues(alpha: alpha) : null,
      onHover: interactive ? Style(bgColor: ink.withValues(alpha: alpha + .04)) : null,
      onFocusVisible: interactive ? Style(bgColor: ink.withValues(alpha: alpha + .12)) : null,
      onDisabled: Style(color: muted, iconColor: muted),
      transition: const [
        .fields({.bgColor, .color, .iconColor}, Duration(milliseconds: 150), Curves.easeOut),
      ],
    ).merge(theme.getVar<Style>(M2ListTile)).merge(group?.itemStyle).merge(style);
    return ListTile(
      style: surface,
      spacing: group?.spacing ?? 12,
      selected: selected,
      disabled: disabled,
      onTap: onTap,
      itemBuilder: interactive ? (item) => item.withRipple(color: ink, opacity: .10) : null,
      leading: leading,
      title: title,
      subtitle: subtitle == null
          ? null
          : Div(
              style: Style(
                fontSize: 14,
                lineHeight: 20 / 14,
                color: disabled ? muted : theme.currentColor.withValues(alpha: .60),
              ),
              child: subtitle,
            ),
      trailing: trailing,
    );
  }
}
