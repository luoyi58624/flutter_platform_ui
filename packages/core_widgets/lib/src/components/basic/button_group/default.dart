import 'package:core_widgets/cores.dart' show StyleContext;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Border, BorderSide, Style;

import '../../app/index.dart' show TokenExt;
import 'button_group.dart' show ButtonGroupState;

/// 默认按钮组只在主题指定描边颜色时绘制整组外框。
class DefaultButtonGroupState<D> extends ButtonGroupState<D> {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final color = themeData.borderColor;
    final width = themeData.borderWidth ?? 1;
    if (color == null || width <= 0) return base;
    return base.copyWith(
      border: Border.all(borderWidth: width, borderColor: color),
    );
  }

  @override
  Style buildButtonStyle(int index) {
    final base = super.buildButtonStyle(index);
    final vars = StyleContext(context);
    final width = themeData.borderWidth ?? 1;
    Border? border;
    // 只在后一项靠近前一项的一侧画线，避免相邻描边叠成双线。
    if (index > 0 && width > 0) {
      final line = BorderSide(borderWidth: width, borderColor: themeData.borderColor ?? vars.dividerColor);
      final horizontal = widget.axis == .horizontal;
      final rtl = Directionality.of(context) == .rtl;
      border = .only(
        borderTop: horizontal ? .none : line,
        borderLeft: horizontal && !rtl ? line : .none,
        borderRight: horizontal && rtl ? line : .none,
      );
    }
    final white = vars.white;
    return base.copyWith(
      border: border,
      onSelected: Style(bgColor: vars.primary, color: white, iconColor: white),
      onDisabled: const Style(opacity: .45, cursor: SystemMouseCursors.forbidden),
      onFocusVisible: Style(outline: .new(outlineColor: vars.textColor, outlineWidth: 2, outlineOffset: -3)),
    );
  }
}
