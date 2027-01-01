import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show MenuBarState;

import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 菜单栏：共享键盘、展开状态与点击波纹。
class AndroidMenuBarState extends MenuBarState {
  @override
  Widget decorateItem(Div row) => AndroidRowInk.ripple(row);

  @override
  Style buildItemStyle(MenuItem item, bool expanded) {
    final vars = Div.of(context);
    // 根项与栏面在同一次 build 中构造，此时 context 仍在栏面外侧。
    final bar = widget.style?.resolveEnvironment(context);
    final backdrop = vars.currentBgColor;
    final surface = bar?.bgColor == null ? backdrop : Color.alphaBlend(bar!.bgColor!, backdrop);
    final fill = item.style?.resolveEnvironment(context).bgColor ?? themeData?.resolveEnvironment(context).bgColor;
    final ink = bar?.color ?? vars.currentColor;
    final colors = context.useM3
        ? _m3BarItem(vars, surface, fill, ink, expanded)
        : _m2BarItem(vars, surface, fill, ink, expanded, bar?.color == null);
    return colors.style.merge(
      const Style(
        minHeight: 48,
        padding: .symmetric(horizontal: 16),
        alignment: .center,
        userSelect: .none,
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: .1,
        fontWeight: .w500,
      ),
    );
  }
}
