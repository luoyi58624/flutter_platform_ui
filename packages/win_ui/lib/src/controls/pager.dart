import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Positioned, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show FocusUtil;
import 'package:core_widgets/widgets.dart' show PageDriver, PageView;
import 'package:flutter/services.dart';

import 'command.dart';
import 'skin.dart';
import 'symbol.dart';

part 'flip_view.dart';

/// Windows 页码导航。索引从零开始，显示页码从一开始。页数为零时不占位。
///
/// 只构建可见的 [maxVisible] 个槽位；空间允许时保留首尾页，省略号可向前或向后跳一组。
/// 方向键翻一页，Home / End 到两端，Page Up / Down 跳一组。整个控件只占一个 Tab 停点。
/// [onChanged] 为 null 只显示当前页，调用方在处理回调时更新 [selectedIndex]。
class const WinPagerControl({
  super.key,
  required final int pageCount,
  required final int selectedIndex,
  required final ValueChanged<int>? onChanged,
  final int maxVisible = 7,
  final bool showButtons = true,
  final FocusNode? focusNode,
  final bool autofocus = false,
}) extends StatelessWidget {
  this
    : assert(pageCount >= 0),
      assert(selectedIndex == 0 || selectedIndex > 0 && selectedIndex < pageCount),
      assert(maxVisible > 0);

  bool get _pips => false;
  Axis get _axis => .horizontal;

  /// 从当前窗口直接映射索引；不为数十万条记录创建页号列表。
  (int, bool) _slot(int i, int slots) {
    final start = (selectedIndex - slots ~/ 2).clamp(0, pageCount - slots);
    if (!_pips && slots >= 5 && slots < pageCount) {
      if (i == 0) return (0, false);
      if (i == slots - 1) return (pageCount - 1, false);
      if (i == 1 && start > 0) return (math.max(1, selectedIndex - slots + 2), true);
      if (i == slots - 2 && start + slots < pageCount) {
        return (math.min(pageCount - 2, selectedIndex + slots - 2), true);
      }
    }
    return (start + i, false);
  }

  @override
  Widget build(BuildContext context) {
    if (pageCount == 0) return const SizedBox.shrink();
    final s = ControlSkin.of(context);
    final rtl = Directionality.of(context) == .rtl;
    final horizontal = _axis == .horizontal;
    final font = MediaQuery.textScalerOf(context).scale(s.controlFontSize);
    final side = _pips ? 24.0 : math.max(s.controlHeight + 4, font * 1.5 + 6).ceilToDouble();
    final width = _pips ? 20.0 : math.max(side, pageCount.toString().length * font * .66 + 12).ceilToDouble();
    return LayoutBuilder(
      builder: (context, box) {
        final available = horizontal ? box.maxWidth : box.maxHeight;
        final buttons = showButtons && pageCount > 1 && available >= side * 2 + width;
        final room = math.max(0.0, available - (buttons ? side * 2 : 0));
        final limit = math.min(pageCount, maxVisible);
        final slots = room >= width * limit ? limit : (room / width).floor().clamp(1, limit);
        final step = !_pips && slots >= 5 && pageCount > slots ? slots - 2 : slots;
        return Focus(
          focusNode: focusNode,
          autofocus: autofocus,
          canRequestFocus: onChanged != null && pageCount > 1,
          descendantsAreFocusable: false,
          onKeyEvent: (node, key) => _PageKeys.handle(node, key, _axis, rtl, selectedIndex, pageCount, step, onChanged),
          child: Builder(
            builder: (context) {
              final focus = Focus.of(context);
              final edge = math.min(side, horizontal ? box.maxHeight : box.maxWidth);
              Widget cell(int index, {bool jump = false, bool? forward}) {
                final arrow = forward != null;
                final current = !arrow && !jump && index == selectedIndex;
                final allowed = onChanged != null && index >= 0 && index < pageCount;
                final length = arrow ? side : math.min(width, room);
                final fill = current && !_pips;
                final color = !allowed
                    ? s.disabledInk
                    : fill
                    ? s.onHot
                    : s.controlInk;
                final mark = current ? 8.0 : 5.0;
                final Object face;
                final String label;
                if (forward != null) {
                  label = forward ? '下一页' : '上一页';
                  face = WinIcon(_PageKeys.symbol(_axis, rtl, forward), size: 12, color: color);
                } else if (jump) {
                  label = '跳到第 ${index + 1} 页';
                  face = WinIcon(.more, size: 14, color: color);
                } else {
                  label = '第 ${index + 1} 页，共 $pageCount 页';
                  face = _pips
                      ? Div(
                          style: .new(
                            width: mark,
                            height: mark,
                            borderRadius: .circular(mark / 2),
                            bgColor: !allowed
                                ? s.disabledInk
                                : current
                                ? s.stroke
                                : s.muted,
                          ),
                        )
                      : '${index + 1}';
                }
                void select() {
                  FocusUtil.requestFocus(focus, reason: .pointer);
                  if (!current) onChanged!(index);
                }

                return Div(
                  key: ValueKey((index, forward, jump)),
                  semantics: .new(
                    container: true,
                    button: true,
                    label: label,
                    enabled: allowed,
                    selected: arrow || jump ? null : current,
                    onTap: allowed ? select : null,
                  ),
                  disabled: !allowed,
                  selected: current,
                  event: allowed ? .new(behavior: .opaque, onTap: (_) => select()) : null,
                  style: .new(
                    width: horizontal ? length : edge,
                    height: horizontal ? edge : length,
                    fontSize: s.controlFontSize,
                    fontFamily: s.controlFamily,
                    maxLines: 1,
                    lineHeight: 1.2,
                    alignment: .center,
                    userSelect: .none,
                    cursor: SystemMouseCursors.basic,
                    bgColor: fill ? (allowed ? s.hotEdge : s.downFill) : null,
                    color: color,
                    outline: current && focus.hasPrimaryFocus
                        ? s.innerFocus.outline?.copyWith(outlineColor: color)
                        : null,
                    onHover: !allowed || fill ? null : .new(bgColor: s.hotFill),
                    onTap: !allowed || fill ? null : .new(bgColor: s.downFill),
                  ),
                  child: face,
                );
              }

              return Flex(
                direction: _axis,
                mainAxisSize: .min,
                mainAxisAlignment: .center,
                children: [
                  if (buttons) cell(selectedIndex - 1, forward: false),
                  for (var i = 0; i < slots; i++)
                    if (_slot(i, slots) case (final index, final jump)) cell(index, jump: jump),
                  if (buttons) cell(selectedIndex + 1, forward: true),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// 图片浏览与引导页的圆点分页器。可横排或竖排，超出容量时让圆点窗口跟随选择。
class WinPipsPager extends WinPagerControl {
  const WinPipsPager({
    super.key,
    required super.pageCount,
    required super.selectedIndex,
    required super.onChanged,
    super.maxVisible = 5,
    super.showButtons,
    super.focusNode,
    super.autofocus,
    this.orientation = .horizontal,
  });

  /// 竖向排列使用上下键，横向排列遵循文本方向。
  final Axis orientation;

  @override
  bool get _pips => true;
  @override
  Axis get _axis => orientation;
}

/// 翻页命令只在控件自身聚焦时生效，不抢走页内编辑器或其他子项的按键。
abstract final class _PageKeys {
  static WinSymbol symbol(Axis axis, bool rtl, bool forward) =>
      axis == .vertical ? (forward ? .down : .up) : (forward != rtl ? .right : .left);

  static KeyEventResult handle(
    FocusNode node,
    KeyEvent event,
    Axis axis,
    bool rtl,
    int index,
    int count,
    int step,
    ValueChanged<int>? change,
  ) {
    if (!node.hasPrimaryFocus || event is KeyUpEvent || change == null || count < 2) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isAltPressed || keys.isControlPressed || keys.isMetaPressed) return .ignored;
    final target = switch (event.logicalKey) {
      .home => 0,
      .end => count - 1,
      .pageUp => index - step,
      .pageDown => index + step,
      .arrowLeft when axis == .horizontal => index + (rtl ? 1 : -1),
      .arrowRight when axis == .horizontal => index + (rtl ? -1 : 1),
      .arrowUp when axis == .vertical => index - 1,
      .arrowDown when axis == .vertical => index + 1,
      _ => null,
    };
    if (target == null) return .ignored;
    final next = target.clamp(0, count - 1);
    if (index != next) change(next);
    return .handled;
  }
}
