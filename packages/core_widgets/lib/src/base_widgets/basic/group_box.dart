import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 不预设边框的标题分组。标题与正文分别保留语义和元素身份。
///
/// 有界宽度下两槽铺满分组，无界宽度下按内容收缩；装饰由 [style] 或外层绘制器提供。
class const GroupBox({
  super.key,

  /// 标题支持文字、图标或自定义组件；为空时不占标题空间。
  final Object? title,

  /// 分组外观，不参与正文的交互与焦点管理。
  final Style? style,

  /// 标题槽外观，可通过 padding 设置标题与正文的间距。
  final Style? titleStyle,

  /// 正文槽外观，不裁剪或禁用内部控件。
  final Style? contentStyle,

  /// 分组正文，切换标题有无不会重建正文状态。
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: style,
    semantics: Semantics(container: true, explicitChildNodes: true),
    child: LayoutBuilder(
      builder: (_, constraints) => Column(
        mainAxisSize: .min,
        crossAxisAlignment: constraints.hasBoundedWidth ? .stretch : .start,
        children: [
          if (title != null)
            Div(
              key: const ValueKey(#groupTitle),
              style: titleStyle,
              semantics: Semantics(header: true, container: true),
              child: title,
            ),
          Div(key: const ValueKey(#groupContent), style: contentStyle, child: child),
        ],
      ),
    ),
  );
}
