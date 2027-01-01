import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;

import '../../app/index.dart' show Components, Tokens;

part 'default.dart';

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

  /// 分组外观，不参与正文的交互与焦点管理。
  final Style? style,

  /// 标题槽外观，整份替换默认标题样式，可通过 padding 设置标题与正文的间距。
  final Style? titleStyle,

  /// 正文槽外观，不裁剪或禁用内部控件。
  final Style? contentStyle,

  /// 分组正文，切换标题有无不会重建正文状态。
  required final Widget child,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  GroupBoxState createState() => Components.instance.createGroupBoxState();
}

/// 分组的标题和正文独立，保留内容身份和各自的语义。
class GroupBoxState extends State<GroupBox> {
  /// 先合并祖先和实例的主题，再应用各槽显式样式。
  @protected
  GroupBoxThemeData get themeData {
    final local = widget.style?.vars?[Tokens.groupBox] as GroupBoxThemeData?;
    return StyleContext(context).getVar<GroupBoxThemeData>(Tokens.groupBox)?.merge(local) ?? local ?? const .new();
  }

  @override
  Widget build(BuildContext context) {
    final theme = themeData;
    final group = Div(
      style: widget.style ?? theme.style,
      semantics: const .new(container: true, explicitChildNodes: true),
      child: buildGroup(theme),
    );
    final line = theme.dividerColor;
    return line == null ? group : CustomPaint(foregroundPainter: _GroupDivider(line), child: group);
  }

  /// 有限宽度下铺满标题和正文；无界时按内容收缩。
  @protected
  Widget buildGroup(GroupBoxThemeData theme) => LayoutBuilder(
    builder: (_, constraints) => Column(
      mainAxisSize: .min,
      crossAxisAlignment: constraints.hasBoundedWidth ? .stretch : .start,
      children: [
        if (widget.title != null)
          Div(
            key: const ValueKey(#groupTitle),
            style: widget.titleStyle ?? theme.titleStyle ?? _defaultTitleStyle,
            semantics: Semantics(header: true, container: true),
            child: widget.title,
          ),
        Div(key: const ValueKey(#groupContent), style: widget.contentStyle ?? theme.contentStyle, child: widget.child),
      ],
    ),
  );
}
