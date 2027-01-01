import 'package:core_widgets/base_widgets.dart' show BadgeState, DividerState, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';

/// iOS 未读数默认隐藏零值，计数和圆点使用动态系统红。
class IosBadgeState extends BadgeState {
  @override
  bool get showZero => widget.showZero ?? false;

  @override
  Color get bgColor => widget.bgColor ?? IosColors.systemRed.resolveFrom(context);
}

/// 高对比度只改变默认线色，不覆写调用方的线宽与颜色。
class IosDividerState extends DividerState {
  @override
  double get thickness => widget.thickness ?? .5;

  @override
  Color get color => Div.of(context).textColor.withValues(alpha: MediaQuery.highContrastOf(context) ? .5 : .18);
}
