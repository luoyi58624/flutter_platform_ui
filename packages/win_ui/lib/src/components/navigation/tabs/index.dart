import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show TabItem, Tabs, TabsState;
import 'package:core_widgets/cores.dart' show Div, MenuItem, Positioned, Scroll, ScrollState, Stack, Text;
import 'package:core_widgets/style.dart' as core show Border, BorderSide, BoxShadow, Style;
import 'package:flutter/gestures.dart' show PointerScrollEvent, kMiddleMouseButton;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart' show FrameScope;
import '../../basic/command/index.dart';
import '../../layout/draggable/index.dart';
import '../../basic/menu_button/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'document_tabs.dart';
part 'scroll_strip.dart';

/// 经典属性页的页签栏，按标题宽度排列。选中页与正文连成一体。
///
/// [tabs] 各项的 value 必须唯一。可传入正文由基础页签按需挂载；也可只提供标题，
/// 让窗口在 [onChanged] 中切换下方的独立客户区。方向键只移动焦点，回车或空格激活。
class const WinTabs<T extends Object>({
  super.key,
  required final List<base.TabItem<T>> tabs,
  final T? value,
  final ValueChanged<T>? onChanged,
  final bool keepAlive = true,
  final bool disabled = false,
  final bool autofocus = false,
  final core.Style? contentStyle,
}) extends StatelessWidget {
  /// 页签标题栏所占高度，供固定高度的属性页计算可滚动正文尺寸。
  static double stripHeightOf(BuildContext context) =>
      (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(12) * 1.25 + 7;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final edge = Color(skin.dark ? 0xff555555 : 0xffacacac);
    final side = core.BorderSide(borderColor: edge);
    final face = Color(skin.dark ? 0xff383838 : 0xfff0f0f0);
    final paper = skin.paper;
    final h = stripHeightOf(context);
    final body = tabs.any((item) => item.child != null);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final group = base.Tabs<T>(
      value: value,
      tabs: tabs,
      keepAlive: keepAlive,
      disabled: disabled,
      autofocus: autofocus,
      equalWidth: false,
      minTabWidth: 30,
      minTabHeight: h - 2,
      maxTabWidth: 288,
      stripBuilder: tabs.isEmpty ? null : (_, strip) => _OverflowStrip(strip: strip, height: h),
      onChanged: (next) {
        if (next != null) onChanged?.call(next);
      },
      contentStyle: body
          ? core.Style(
              options: skin.lines,
              bgColor: paper,
              padding: const EdgeInsets.all(10),
              border: core.Border.only(borderLeft: side, borderRight: side, borderBottom: side),
            ).merge(contentStyle)
          : null,
      tabStyleBuilder: (_, tab) {
        final active = tab.selected;
        final start = tab.index == 0 ? side : core.BorderSide.none;
        return core.Style(
          options: skin.lines,
          // 按标题收宽，不能让每个页签都占满 maxTabWidth。
          widthFactor: 1,
          heightFactor: 1,
          height: active ? h : h - 2,
          padding: const EdgeInsets.symmetric(horizontal: 3.5),
          color: skin.ink,
          fontSize: 12,
          lineHeight: 1.25,
          maxLines: 1,
          textOverflow: .ellipsis,
          cursor: SystemMouseCursors.basic,
          borderRadius: skin.edges.tab,
          border: core.Border.only(
            borderLeft: rtl ? side : start,
            borderTop: side,
            borderRight: rtl ? start : side,
            borderBottom: active ? core.BorderSide(borderColor: paper) : side,
          ),
          bgColor: active ? paper : face,
          onDisabled: core.Style(color: skin.muted),
          onHover: active ? null : core.Style(bgColor: Color(skin.dark ? 0xff394857 : 0xffe5f3ff)),
          onFocusVisible: core.Style(outline: skin.focus.outline?.copyWith(outlineOffset: -3)),
        );
      },
      tabBuilder: (_, tab, row) => Padding(
        padding: EdgeInsets.only(top: tab.selected ? 0 : 2),
        child: row,
      ),
    );
    // 底线只铺在页签背后，已选页签的白色下沿必须能覆盖它。
    return Stack(
      fit: .passthrough,
      children: [
        Positioned.fill(
          child: Div(
            style: .new(
              options: skin.lines,
              border: .only(borderBottom: side),
            ),
          ),
        ),
        group,
      ],
    );
  }
}
