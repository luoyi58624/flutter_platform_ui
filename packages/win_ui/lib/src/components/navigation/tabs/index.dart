import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show TabItem, TabItemState, Tabs, TabsState, Tooltip;
import 'package:core_widgets/cores.dart' show Div, MenuItem, Positioned, Scroll, ScrollState, Stack, Text;
import 'package:core_widgets/style.dart' as core show BorderSide, Style;
import 'package:flutter/gestures.dart' show PointerScrollEvent, kMiddleMouseButton;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart' show FrameScope;
import '../../basic/command/index.dart';
import '../../layout/draggable/index.dart';
import '../../basic/action_button/index.dart' show WinMenuButton;
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'document_tabs.dart';
part 'scroll_strip.dart';

/// 经典属性页的页签按内容排列，选中标题与正文连成一体。
class WinTabsState<T> extends base.TabsState<T> {
  /// 供属性表给正文预留精确高度。
  static double stripHeightOf(BuildContext context) =>
      (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(12) * 1.25 + 7;

  late double _height;
  late core.BorderSide _side;
  late ControlSkin _skin;

  @override
  bool get equalWidth => widget.equalWidth ?? false;

  @override
  core.Style buildDefaultStyle() {
    _skin = ControlSkin.of(context);
    _side = .new(borderColor: .new(_skin.dark ? 0xff555555 : 0xffacacac));
    _height = stripHeightOf(context);
    return super.buildDefaultStyle().merge(
      .new(
        options: _skin.lines,
        minHeight: _height - 2,
        widthFactor: 1,
        heightFactor: 1,
        padding: const .symmetric(horizontal: 3.5),
        color: _skin.ink,
        fontSize: 12,
        lineHeight: 1.25,
        maxLines: 1,
        textOverflow: .ellipsis,
        cursor: SystemMouseCursors.basic,
        borderRadius: _skin.edges.tab,
        onDisabled: .new(color: _skin.muted),
        onFocusVisible: .new(outline: _skin.focus.outline?.copyWith(outlineOffset: -3)),
      ),
    );
  }

  @override
  core.Style? get contentStyle => widget.tabs.any((item) => item.child != null)
      ? core.Style(
          options: _skin.lines,
          bgColor: _skin.paper,
          padding: .all(10),
          border: .only(borderLeft: _side, borderRight: _side, borderBottom: _side),
        ).merge(widget.contentStyle)
      : null;

  @override
  core.Style buildTabStyle(BuildContext context, base.TabItemState<T> tab) {
    final active = tab.selected;
    final start = tab.index == 0 ? _side : core.BorderSide.none;
    final rtl = Directionality.of(context) == .rtl;
    return .new(
      height: active ? _height : _height - 2,
      border: .only(
        borderLeft: rtl ? _side : start,
        borderTop: _side,
        borderRight: rtl ? start : _side,
        borderBottom: active ? .new(borderColor: _skin.paper) : _side,
      ),
      bgColor: active ? _skin.paper : .new(_skin.dark ? 0xff383838 : 0xfff0f0f0),
      onHover: active ? null : .new(bgColor: .new(_skin.dark ? 0xff394857 : 0xffe5f3ff)),
    );
  }

  @override
  Widget buildTab(BuildContext context, base.TabItemState<T> tab, Div row) => Padding(
    padding: .only(top: tab.selected ? 0 : 2),
    child: row,
  );

  @override
  Widget buildStrip(BuildContext context, Widget strip) => widget.tabs.isEmpty
      ? strip
      : Stack(
          fit: .passthrough,
          children: [
            // 底线只铺在页签背后，不盖住已选页签的下沿。
            Positioned.fill(
              child: Div(
                style: .new(
                  options: _skin.lines,
                  border: .only(borderBottom: _side),
                ),
              ),
            ),
            _OverflowStrip(strip: strip, height: _height),
          ],
        );
}
