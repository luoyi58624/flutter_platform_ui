import 'package:core_widgets/base_widgets.dart' show Divider;

import '../../../core.dart';

part 'm2.dart';
part 'm3.dart';

/// 跟随明暗和当前前景色的分隔线；size 提供整条线所占的留白。
class const AndroidDivider({
  super.key,
  final bool vertical = false,
  final double? size,
  final double thickness = 1,
  final double? indent,
  final double gap = 12,
  final Color? color,
  final Style? style,
  final Object? child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    return Divider(
      vertical: vertical,
      size: size,
      thickness: thickness,
      indent: indent,
      gap: gap,
      color:
          color ??
          vars.getStyle(Tokens.divider)?.bgColor ??
          (context.useM3 ? vars.dividerColor : vars.currentColor.withValues(alpha: .12)),
      style: style,
      child: child,
    );
  }
}
