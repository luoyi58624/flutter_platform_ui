import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;

/// [Tokens.groupBox]：标题分组的样式，不改变正文的焦点与布局。
@immutable
class const GroupBoxThemeData({
  /// 分组外观。
  final Style? style,

  /// 标题样式，可用内边距控制标题到正文的间隔。
  final Style? titleStyle,

  /// 正文样式。
  final Style? contentStyle,

  /// 下边线颜色，未设置不绘制。
  final Color? dividerColor,
}) implements ElMergeModel<GroupBoxThemeData> {
  @override
  GroupBoxThemeData merge(GroupBoxThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          titleStyle: titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
          contentStyle: contentStyle?.merge(other.contentStyle) ?? other.contentStyle,
          dividerColor: other.dividerColor ?? dividerColor,
        );
}

/// 标题分组，默认标题加粗并与正文留出间距。标题与正文分别保留语义和元素身份。
///
/// 有界宽度下两槽铺满分组，无界宽度下按内容收缩；装饰由 [style] 或外层绘制器提供。
class const GroupBox({
  super.key,

  /// 标题支持文字、图标或自定义组件；为空时不占标题空间。
  final Object? title,

  /// 在 [Tokens.groupBox] 之上覆盖各槽外观。
  final GroupBoxThemeData? themeData,

  /// 分组外观，不参与正文的交互与焦点管理。
  final Style? style,

  /// 标题槽外观，整份替换默认标题样式，可通过 padding 设置标题与正文的间距。
  final Style? titleStyle,

  /// 正文槽外观，不裁剪或禁用内部控件。
  final Style? contentStyle,

  /// 分组正文，切换标题有无不会重建正文状态。
  required final Widget child,
}) extends StatelessWidget {
  static const _defaultTitleStyle = Style(fontWeight: .w600, color: .new(0xff344563), padding: .only(bottom: 8));

  @override
  Widget build(BuildContext context) {
    final shared = StyleContext(context).getVar<GroupBoxThemeData>(Tokens.groupBox);
    final theme = shared?.merge(themeData) ?? themeData;
    final group = Div(
      style: style ?? theme?.style,
      semantics: Semantics(container: true, explicitChildNodes: true),
      child: LayoutBuilder(
        builder: (_, constraints) => Column(
          mainAxisSize: .min,
          crossAxisAlignment: constraints.hasBoundedWidth ? .stretch : .start,
          children: [
            if (title != null)
              Div(
                key: const ValueKey(#groupTitle),
                style: titleStyle ?? theme?.titleStyle ?? _defaultTitleStyle,
                semantics: Semantics(header: true, container: true),
                child: title,
              ),
            Div(key: const ValueKey(#groupContent), style: contentStyle ?? theme?.contentStyle, child: child),
          ],
        ),
      ),
    );
    final line = theme?.dividerColor;
    return line == null ? group : CustomPaint(foregroundPainter: _GroupDivider(line), child: group);
  }
}

/// 底线画在正文上方，不增加分组高度，也不裁剪子控件。
class const _GroupDivider(final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTWH(0, size.height - 1, size.width, 1), Paint()..color = color);

  @override
  bool shouldRepaint(_GroupDivider oldDelegate) => oldDelegate.color != color;
}
