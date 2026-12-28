import 'package:win_example/src/ui.dart';

/// 热力图在行背景之上，行高亮时只让出单元格的底色和分隔线。
/// 订阅行的变量而非单元格的悬停位；同一行内横移不刷新表格或重建文字。
class const TaskMetricCell({
  super.key,
  required final Color? heat,
  required final Color? border,
  required final EdgeInsets padding,
  required final Alignment alignment,
  required final Widget? child,
}) extends StatelessWidget {
  static const _highlight = Style(vars: {#_taskRowHighlight: true});

  static TableStyle rowHighlights(TableStyle defaults) => defaults.copyWith(
    row: defaults.row.merge(const Style(onHover: _highlight, onSelected: _highlight)),
  );

  @override
  Widget build(BuildContext context) {
    final highlighted = (heat != null || border != null) && Div.of(context).getVar<bool>(#_taskRowHighlight) == true;
    return Div(
      style: .new(
        width: '100%',
        height: '100%',
        padding: padding,
        alignment: alignment,
        bgColor: highlighted ? null : heat,
        border: highlighted || border == null ? null : .only(borderRight: .new(borderColor: border)),
        // 相邻行的热力底色也要共用物理边界，否则下一行会在当前行的末像素上混入黄色。
        options: WinComponents.nativeLines,
      ),
      child: child,
    );
  }
}
