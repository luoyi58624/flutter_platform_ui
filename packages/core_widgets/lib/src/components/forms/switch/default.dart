import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'switch.dart' show SwitchState;

/// 默认开关的外观，不参与其他平台的绘制。
class DefaultSwitchState extends SwitchState {
  @override
  Widget buildIndicator(BuildContext context) {
    final theme = themeData;
    assert(theme?.trackStyle != null && theme?.thumbStyle != null, '请在 Tokens.switchControl 配置轨道和滑块。');
    final direction = Directionality.of(context);
    return ValueListenableBuilder<double?>(
      valueListenable: dragPosition,
      child: Div(selected: value, disabled: widget.disabled, style: theme!.thumbStyle),
      builder: (_, preview, child) => Div(
        selected: value,
        disabled: widget.disabled,
        style: theme.trackStyle!.merge(
          .new(
            alignment: AlignmentDirectional((preview ?? (value ? 1 : 0)) * 2 - 1, 0).resolve(direction),
            opacity: loading ? .6 : null,
          ),
        ),
        child: child,
      ),
    );
  }
}
