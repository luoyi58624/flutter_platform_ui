import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, MenuItem, PopupState, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show Shortcut;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';

import '../menus/index.dart';
import 'command.dart';
import 'skin.dart';
import 'symbol.dart';

/// 可保持按下的命令。选中只改变当前节点的绘制和读屏状态，不替换键盘焦点。
class const WinToggleButton({
  super.key,
  required final Object child,
  required final bool value,
  required final ValueChanged<bool>? onChanged,
  final FocusNode? focusNode,
  final String? semanticLabel,
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = ControlSkin.of(context);
    final enabled = onChanged != null;
    final filled = s.contrast || s.fluent;
    final fill = filled ? s.accent : s.downFill;
    final ink = filled ? s.onAccent : s.controlInk;
    final hot = filled ? Color.lerp(fill, ink, .10)! : Color.lerp(fill, s.stroke, .12)!;
    void toggle() => onChanged?.call(!value);
    return Div(
      focusNode: focusNode,
      disabled: !enabled,
      selected: value,
      event: Button.wrapEvent(onTap: enabled ? (_) => toggle() : null),
      semantics: .new(
        container: true,
        mergeDescendants: true,
        enabled: enabled,
        button: true,
        toggled: value,
        label: semanticLabel,
        onTap: enabled ? toggle : null,
      ),
      style: s.pushSurface
          .merge(
            .new(
              minWidth: s.fluent ? 64 : 32,
              minHeight: s.controlHeight,
              alignment: .center,
              widthFactor: 1,
              heightFactor: 1,
              padding: const .symmetric(horizontal: 10, vertical: 3),
              fontSize: s.controlFontSize,
              fontFamily: s.controlFamily,
              lineHeight: 1.25,
              cursor: SystemMouseCursors.basic,
              userSelect: .none,
              borderRadius: s.aero ? .circular(3) : null,
              onFocusVisible: s.innerFocus,
              onSelected: .new(
                bgColor: fill,
                color: ink,
                iconColor: ink,
                border: .all(borderColor: filled ? s.stroke : s.hotEdge),
                onHover: .new(bgColor: hot),
                onTap: .new(bgColor: .lerp(hot, ink, .14)),
              ),
            ),
          )
          .merge(style),
      child: child,
    );
  }
}

/// 带下拉箭头的对话框按钮。整块执行展开，F4 和 Alt+↓ 也可操作。
/// 工具栏上的平面菜单按钮使用 `WinMenuButton`。
class WinDropDownButton extends StatefulWidget {
  const WinDropDownButton({
    super.key,
    required this.child,
    this.items = const [],
    this.getItems,
    this.focusNode,
    this.disabled = false,
    this.semanticLabel,
  });

  /// 按钮标题或自定义图文内容。
  final Object child;
  final List<MenuItem> items;

  /// 动态菜单优先。请不要在读取时产生副作用。
  final ValueGetter<List<MenuItem>>? getItems;
  final FocusNode? focusNode;
  final bool disabled;
  final String? semanticLabel;

  @override
  State<WinDropDownButton> createState() => _DropDownState();
}

/// 主操作和展开区共享一个外框。主操作不可用时仍可从右侧选择其他命令。
class WinSplitButton extends WinDropDownButton {
  const WinSplitButton({
    super.key,
    required super.child,
    required this.onPressed,
    super.items,
    super.getItems,
    super.focusNode,
    super.disabled,
    super.semanticLabel,
    this.menuLabel = '更多选项',
  });

  /// Enter、空格和主区域点击只执行该命令，不打开菜单。
  final VoidCallback? onPressed;
  final String menuLabel;
}

class _DropDownState extends State<WinDropDownButton> {
  final _popup = GlobalKey<PopupState>();
  bool _open = false;
  bool get _enabled => !widget.disabled && (widget.items.isNotEmpty || widget.getItems != null);

  void _toggle() => _popup.currentState?.toggle();

  /// 只响应完整组合；Alt+F4 仍归所在窗口处理。
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!_enabled || event is! KeyDownEvent) return .ignored;
    if (const Shortcut(.f4).matches(event) || const Shortcut(.arrowDown, alt: true).matches(event)) {
      if (!_open) _toggle();
      return .handled;
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final s = ControlSkin.of(context);
    final split = widget is WinSplitButton ? widget as WinSplitButton : null;
    final action = widget.disabled ? null : split?.onPressed;
    final enabled = _enabled || action != null;
    final body = switch (widget.child) {
      final String label => Text(label, style: const .new(maxLines: 1, textOverflow: .ellipsis)),
      final Widget content => content,
      _ => throw ArgumentError.value(widget.child, 'child', '需要文字或组件'),
    };
    final arrow = WinIcon(.down, size: s.fluent ? 12 : 10);
    final surface = Style(
      fontSize: s.controlFontSize,
      fontFamily: s.controlFamily,
      lineHeight: 1.25,
      minHeight: s.controlHeight - 2,
      color: s.controlInk,
      iconColor: s.controlInk,
      padding: const .symmetric(horizontal: 9, vertical: 2),
      onHover: .new(bgColor: s.hotFill),
      onTap: .new(bgColor: s.downFill),
      onSelected: .new(bgColor: s.downFill),
    );
    Widget command(Widget content) => WinCommandButton(
      style: surface,
      selected: split == null && _open,
      semanticLabel: widget.semanticLabel,
      focusNode: widget.focusNode,
      onPressed: split != null ? action : (_enabled ? _toggle : null),
      child: content,
    );

    final unit = 1 / View.of(context).devicePixelRatio;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _key,
      child: WinPopupMenu(
        popupKey: _popup,
        triggers: const {},
        onOpenChanged: (v) {
          if (mounted && _open != v) setState(() => _open = v);
        },
        items: _enabled ? widget.items : const [],
        getItems: _enabled ? widget.getItems : null,
        child: Div(
          semantics: .new(expanded: _open),
          style: .new(
            options: ControlSkin.nativeEdges,
            bgColor: enabled ? s.pushSurface.bgColor : s.pushSurface.onDisabled?.bgColor,
            border: .all(borderColor: _open ? s.hotEdge : (enabled ? s.edge : s.editDisabled)),
            borderRadius: s.aero ? .circular(3) : null,
            onHover: enabled ? .new(border: .all(borderColor: s.hotEdge)) : null,
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final width = math.min(bounds.maxWidth, s.fluent ? 32.0 : 22.0);
              final height = math.max(
                s.controlHeight - 2 * unit,
                MediaQuery.textScalerOf(context).scale(s.controlFontSize) * 1.25 + 4,
              );
              return SizedBox(
                height: height,
                child: split == null
                    ? command(
                        Row(
                          mainAxisSize: .min,
                          children: [
                            Flexible(child: body),
                            const SizedBox(width: 8),
                            arrow,
                          ],
                        ),
                      )
                    : Row(
                        mainAxisSize: .min,
                        crossAxisAlignment: .stretch,
                        children: [
                          Flexible(child: command(body)),
                          SizedBox(
                            width: width,
                            child: WinCommandButton(
                              semanticLabel: split.menuLabel,
                              onPressed: _enabled ? _toggle : null,
                              selected: _open,
                              style: surface.merge(
                                .new(
                                  options: ControlSkin.nativeEdges,
                                  padding: .zero,
                                  border: Directionality.of(context) == .ltr
                                      ? .only(borderLeft: .new(borderColor: s.edge))
                                      : .only(borderRight: .new(borderColor: s.edge)),
                                ),
                              ),
                              child: arrow,
                            ),
                          ),
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}
