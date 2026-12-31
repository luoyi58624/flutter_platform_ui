import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../foundation/toggle/style.dart' show defaultToggleStyle;
import 'switch.dart' show SwitchState;

/// 默认开关的外观，不参与其他平台的绘制。
class DefaultSwitchState extends SwitchState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    return widget.style == null && widget.builder == null ? defaultToggleStyle.merge(base) : base;
  }

  @override
  Widget buildIndicator(BuildContext context) {
    if (widget.style != null && widget.label == null && widget.labelBuilder == null) return const SizedBox.shrink();
    final theme = themeData;
    return Div(
      style: _trackStyle(context).merge(theme?.trackStyle),
      child: Div(style: _thumbStyle.merge(theme?.thumbStyle)),
    );
  }

  Style _trackStyle(BuildContext context) => .new(
    width: 40,
    height: 22,
    padding: const .all(3),
    borderRadius: const .all(.circular(11)),
    direction: Directionality.maybeOf(context),
    alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    bgColor: .new(value ? 0xff2861dd : 0xff78869b),
    opacity: loading ? .6 : 1,
  );
}

const _thumbStyle = Style(width: 16, height: 16, borderRadius: .all(.circular(8)), bgColor: .new(0xffffffff));
