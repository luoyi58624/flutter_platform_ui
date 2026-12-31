part of 'index.dart';

extension on AndroidTooltip {
  /// 局部主题只改底色时，不能把预设的反色文字搬到新底色上。实例指定的字色仍优先。
  Color? _m3Foreground(BuildContext context, StyleContext vars, Style? panel) {
    if (panel?.bgColor == vars.inverseSurface) return panel?.color ?? vars.onInverseSurface;
    if (panel?.color == vars.onInverseSurface) return style?.resolveEnvironment(context).color;
    return panel?.color;
  }
}
