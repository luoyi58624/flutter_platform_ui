import 'package:core_widgets/base_widgets.dart' show DividerState;

import '../../../core.dart';

/// M2 随当前前景色变化，M3 使用主题提供的分隔线色。
class AndroidDividerState extends DividerState {
  @override
  double get gap => widget.gap ?? 12;

  @override
  Color get color {
    final vars = Div.of(context);
    return context.useM3 ? vars.dividerColor : vars.currentColor.withValues(alpha: .12);
  }
}
