import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip;

import '../../../commons/contrast.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 文字提示。悬停、长按、读屏和弹层生命周期复用基础 [Tooltip]。
class const AndroidTooltip({
  super.key,
  required final Object message,
  required final Widget child,
  final Style? style,
  final bool? arrow,
  final PopupPlacement placement = .top,
  final double spacing = 8,
  final GlobalKey<PopupState>? popupKey,
  final Set<PopupTrigger> triggers = const {.hover, .longPress},
  final PopupTransition? transition = Tooltip.fadeTransition,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _buildM2(context);
}
