import 'package:core_widgets/base_widgets.dart' show Divider;

import '../../core.dart';
import '../../theme.dart';

/// 跟随明暗和当前前景色的分隔线；size 提供整条线所占的留白。
class const M2Divider({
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
  Widget build(BuildContext context) => M2Theme.withDefaults(
    context,
    (context) => Divider(
      vertical: vertical,
      size: size,
      thickness: thickness,
      indent: indent,
      gap: gap,
      color: color ?? Div.of(context).currentColor.withValues(alpha: .12),
      style: style,
      child: child,
    ),
  );
}
