import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show GroupBox;

import '../../theme.dart';

/// 分组标题与分隔线的共享外观；通过 Style.vars 中的类型键安装。
@immutable
class M2GroupBoxThemeData {
  const M2GroupBoxThemeData({this.titleStyle, this.titlePadding, this.dividerColor});

  /// 标题文字样式，优先于主色、14 字号与 500 字重。
  final Style? titleStyle;

  /// 标题留白，默认左/上/右/下分别为 16/16/16/8。
  final EdgeInsetsGeometry? titlePadding;

  /// 底部一像素分隔线；默认当前前景色的 12%。
  final Color? dividerColor;

  /// 局部字段覆盖共享字段，标题样式逐属性合并。
  M2GroupBoxThemeData merge(M2GroupBoxThemeData? other) => other == null
      ? this
      : M2GroupBoxThemeData(
          titleStyle: titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
          titlePadding: other.titlePadding ?? titlePadding,
          dividerColor: other.dividerColor ?? dividerColor,
        );
}

/// Material 2 分组：主色标题和全宽底线，不绘制桌面式包围边框。
class const M2GroupBox({
  super.key,

  /// 可选标题，支持文字、图标和自定义组件。
  final Object? title,

  /// 正文内容，不随标题或外观变化丢失元素状态。
  required final Widget child,

  /// 分组外观，优先于祖先以 M2GroupBox 为键提供的 Style。
  final Style? style,

  /// 正文内边距等样式，不影响内部字段状态与交互。
  final Style? contentStyle,

  /// 本实例的标题与底线外观，覆盖同类型共享主题。
  final M2GroupBoxThemeData? themeData,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final vars = Div.of(context);
    final theme = (vars.getVar<M2GroupBoxThemeData>(M2GroupBoxThemeData) ?? const M2GroupBoxThemeData()).merge(
      themeData,
    );
    return CustomPaint(
      foregroundPainter: _GroupDivider(theme.dividerColor ?? vars.currentColor.withValues(alpha: .12)),
      child: GroupBox(
        title: title,
        style: vars.getVar<Style>(M2GroupBox)?.merge(style) ?? style,
        titleStyle: Style(
          padding: theme.titlePadding ?? EdgeInsets.fromLTRB(16, 16, 16, 8),
          fontSize: 14,
          lineHeight: 20 / 14,
          fontWeight: .w500,
          letterSpacing: .1,
          color: vars.primary,
        ).merge(theme.titleStyle),
        contentStyle: contentStyle,
        child: child,
      ),
    );
  });
}

/// 底线画在正文上方，不增加分组高度，也不裁剪子控件。
class _GroupDivider(this.color) extends CustomPainter {
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), Paint()..color = color);

  @override
  bool shouldRepaint(_GroupDivider oldDelegate) => oldDelegate.color != color;
}
