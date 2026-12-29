import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show InputState, SelectOption;
import 'package:core_widgets/cores.dart'
    show Div, Scroll, ScrollState, VirtualList, KeepFocusScope, Popup, PopupPlacement, PopupState, StopPropagation;
import 'package:core_widgets/style.dart' as core show BoxShadow, Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'command.dart';
import 'input.dart';
import 'selection_item.dart';
import 'skin.dart';
import 'symbol.dart';

/// 保留自由输入的 Windows 搜索框。可自行按匹配度返回 [suggestions]，不要求输入值等于某个候选。
///
/// 上下键只移动高亮，Enter 选择高亮项或提交原文。放大镜始终提交原文，Esc 只关闭建议。
/// 常规模式选择建议不改写查询；启用 [historyMode] 可把建议填入编辑框后继续修改。
class const WinSearchBox<T extends Object>({
  super.key,
  final String? value,
  final ValueNotifier<String>? modelValue,
  final String placeholder = '搜索',
  final String searchLabel = '搜索',
  final ValueChanged<String>? onChanged,
  final ValueChanged<String>? onSubmitted,
  final List<SelectOption<T>> Function(String query)? suggestions,
  final ValueChanged<T>? onSelected,
  final bool autofocus = false,
  final bool disabled = false,
  final FocusNode? focusNode,
  final core.Style? style,
  final double maxHeight = 320,

  /// 作为可编辑的历史组合框：按钮和 F4 请求空查询的完整列表。
  /// 选择记录只回填，不自动执行；再次按 Enter 才提交。输入仍可自由编辑。
  final bool historyMode = false,
}) extends StatefulWidget {
  @override
  State<WinSearchBox<T>> createState() => WinSearchBoxState<T>();
}

/// 不暴露内部浮层。可通过 GlobalKey 从应用的查找快捷键聚焦或清空正文。
class WinSearchBoxState<T extends Object> extends State<WinSearchBox<T>> {
  final _field = GlobalKey<InputState>();
  final _popup = GlobalKey<PopupState>();
  final _ownFocus = FocusNode(debugLabel: '搜索框');
  final _scroll = GlobalKey<ScrollState>();
  final _revision = ValueNotifier(0);
  List<SelectOption<T>> _items = const [];
  int _index = -1;
  bool _all = false, _filling = false;
  FocusNode get _focus => widget.focusNode ?? _ownFocus;

  String get text => _field.currentState?.text ?? widget.modelValue?.value ?? widget.value ?? '';
  bool get isOpen => _popup.currentState?.isOpen ?? false;
  bool get _composing => _field.currentState?.isComposing == true;
  double _extent(BuildContext context) => widget.historyMode && !ControlSkin.of(context).fluent
      ? math.max(23, MediaQuery.textScalerOf(context).scale(13) * 1.25 + 6)
      : math.max(40, MediaQuery.textScalerOf(context).scale(14) * 1.35 + 14);

  void requestFocus({bool selectAll = false}) {
    if (widget.disabled) return;
    _focus.requestFocus();
    if (selectAll && !_composing) _field.currentState?.selectAll();
  }

  void clear() => _field.currentState?.clear();
  void close() => _popup.currentState?.close();

  @override
  void didUpdateWidget(WinSearchBox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && isOpen && !_composing) _show(text, keep: true, all: _all);
    });
  }

  /// 只在用户输入时打开。不把失焦时由输入法补交的内容当作新一轮查询。
  void _show(String query, {bool keep = false, bool all = false}) {
    if (widget.disabled || !_focus.hasFocus || !all && query.trim().isEmpty || widget.suggestions == null) {
      close();
      return;
    }
    final previous = keep && _index >= 0 ? _items[_index].value : null;
    _all = all;
    _items = widget.suggestions!(all ? '' : query);
    _index = previous == null ? -1 : _items.indexWhere((o) => !o.disabled && o.value == previous);
    if (_items.isEmpty) {
      close();
      return;
    }
    if (!isOpen) _popup.currentState?.open();
    _revision.value++;
    if (_scroll.currentState case final scroll? when !keep && scroll.offset != 0) scroll.jumpTo(0);
  }

  void _toggleHistory() {
    if (_composing || widget.disabled) return;
    if (isOpen) {
      close();
      return;
    }
    if (_focus.hasFocus) {
      _show('', all: true);
    } else {
      requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.historyMode && !_composing) _show('', all: true);
      });
    }
  }

  void _submit({bool raw = false}) {
    if (_composing || widget.disabled) return;
    if (!raw && isOpen && _index >= 0) {
      _choose(_items[_index]);
      return;
    }
    close();
    widget.onSubmitted?.call(text);
  }

  void _choose(SelectOption<T> option) {
    if (!isOpen || widget.disabled || _composing || option.disabled || !_items.contains(option)) return;
    close();
    if (widget.historyMode) {
      _filling = true;
      try {
        final field = _field.currentState!;
        field.closeHistoryRun();
        field.replaceRange(0, field.text.length, option.text);
        field.closeHistoryRun();
        requestFocus(selectAll: true);
      } finally {
        _filling = false;
      }
      widget.onSelected?.call(option.value);
      return;
    }
    if (widget.onSelected != null) {
      widget.onSelected!(option.value);
    } else {
      widget.onSubmitted?.call(option.text);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_composing || widget.disabled || event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    if (widget.historyMode &&
        event is KeyDownEvent &&
        (key == LogicalKeyboardKey.f4 && !HardwareKeyboard.instance.isAltPressed ||
            HardwareKeyboard.instance.isAltPressed &&
                (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp))) {
      _toggleHistory();
      return .handled;
    }
    // 物理键盘选择建议并未完成本轮编辑，不能让搜索动作再提交一次或结束输入会话。
    if (isOpen && _index >= 0 && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter)) {
      if (event is KeyDownEvent) _submit();
      return .handled;
    }
    if (key == LogicalKeyboardKey.escape && isOpen) {
      close();
      return .handled;
    }
    if (key == LogicalKeyboardKey.tab) close();
    final forward = key == LogicalKeyboardKey.arrowDown;
    if (!forward && key != LogicalKeyboardKey.arrowUp) return .ignored;
    final mods = HardwareKeyboard.instance;
    if (mods.isShiftPressed || mods.isControlPressed || mods.isAltPressed || mods.isMetaPressed) return .ignored;
    if (!isOpen) _show(text, all: widget.historyMode);
    if (!isOpen || _items.isEmpty) return .ignored;
    final origin = _index == -1 && !forward ? 0 : _index;
    for (int step = 1; step <= _items.length; ++step) {
      final next = (origin + (forward ? step : -step)) % _items.length;
      if (_items[next].disabled) continue;
      _index = next;
      _revision.value++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !isOpen || _index < 0 || _scroll.currentState == null) return;
        final p = _scroll.currentState!;
        final h = _extent(context);
        final start = _index * h;
        final last = start + h - p.viewportDimension;
        if (start < p.offset || last > p.offset) {
          p.jumpTo((start < p.offset ? start : last).clamp(0, p.maxScrollExtent));
        }
      });
      break;
    }
    return .handled;
  }

  Widget _list(BuildContext context) => ValueListenableBuilder(
    valueListenable: _revision,
    builder: (context, _, _) {
      final skin = ControlSkin.of(context);
      final extent = _extent(context);
      final line = skin.lineExtent(context);
      final options = _items;
      return LayoutBuilder(
        builder: (context, box) => SizedBox(
          width: box.minWidth,
          height: math.min(widget.maxHeight, extent * options.length + 2 * line),
          child: Div(
            style: .new(
              bgColor: skin.paper,
              boxShadow: const [core.BoxShadow(color: .new(0x26000000), blurRadius: 10, offset: .new(0, 4))],
            ),
            child: Div(
              style: .new(
                options: skin.lines,
                border: .all(borderColor: skin.edge),
                padding: .all(line),
              ),
              child: ExcludeFocus(
                child: Scroll(
                  key: _scroll,
                  children: [
                    VirtualList.builder(
                      itemExtent: extent,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final option = options[i];
                        final content = Div(
                          style: core.Style(
                            alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                            color: option.disabled ? skin.muted : skin.ink,
                            fontSize: widget.historyMode ? 13 : 14,
                            maxLines: 1,
                            textOverflow: .ellipsis,
                            padding: EdgeInsets.symmetric(horizontal: widget.historyMode ? 5 : 12),
                          ),
                          child: Row(
                            children: [
                              if (option.leading != null && box.minWidth >= 98) ...[
                                SizedBox(
                                  width: 22,
                                  child: Center(child: Div(child: option.leading)),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Div(
                                  style: const core.Style(maxLines: 1, textOverflow: .ellipsis),
                                  child: option.label ?? option.text,
                                ),
                              ),
                              if (option.trailing != null && box.minWidth >= 180) ...[
                                const SizedBox(width: 8),
                                // 让短说明紧贴尾端，不能平均分配剩余空间并把主标签提前截成省略号。
                                Div(
                                  style: .new(maxWidth: (box.minWidth - 56) / 3),
                                  child: Div(
                                    style: core.Style(
                                      color: skin.muted,
                                      fontSize: 12,
                                      maxLines: 1,
                                      textOverflow: .ellipsis,
                                    ),
                                    child: option.trailing,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                        if (option.disabled) return Div(semantics: .new(enabled: false), child: content);
                        return WinSelectionItem(
                          key: ValueKey(option.value),
                          semanticLabel: option.text,
                          selected: i == _index,
                          onSelect: () => _choose(option),
                          child: content,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return KeepFocusScope(
      child: Builder(
        builder: (context) {
          final group = KeepFocusScope.groupOf(context);
          return TapRegion(
            groupId: group,
            onTapOutside: (_) => close(),
            child: Popup(
              key: _popup,
              matchMinWidth: true,
              placement: PopupPlacement.bottomLeading(context),
              anchorPolicy: const (hideWhenClipped: true, sideWidthFloor: null, minPanelHeight: 0.0),
              onOpening: (_) => !widget.disabled && _focus.hasFocus && _items.isNotEmpty,
              onOpenChanged: (opened) {
                if (!opened) _index = -1;
              },
              popupBuilder: (_, child) => TapRegion(groupId: group, child: child),
              builder: _list,
              child: WinInput(
                key: _field,
                modelValue: widget.modelValue,
                value: widget.value,
                focusNode: _focus,
                autofocus: widget.autofocus,
                disabled: widget.disabled,
                clearable: !widget.historyMode,
                placeholder: widget.placeholder,
                style: widget.historyMode
                    ? const core.Style(padding: EdgeInsetsDirectional.only(start: 5)).merge(widget.style)
                    : widget.style,
                inputConfiguration: widget.historyMode ? null : const TextInputConfiguration(inputAction: .search),
                onBlur: (_) => close(),
                onPressed: (_) {
                  if (!widget.historyMode && !isOpen && !_composing) _show(text);
                },
                onKeyEvent: _key,
                onChanged: (value) {
                  if (!_filling) _show(value);
                  widget.onChanged?.call(value);
                },
                onSubmitted: (_) => _submit(),
                suffix: StopPropagation(
                  child: WinCommandButton(
                    tooltip: widget.historyMode ? '显示历史记录' : widget.searchLabel,
                    width: 22,
                    height: 22,
                    onPressed: widget.disabled
                        ? null
                        : widget.historyMode
                        ? _toggleHistory
                        : () => _submit(raw: true),
                    child: WinIcon(
                      widget.historyMode ? .down : .search,
                      size: widget.historyMode ? 11 : 14,
                      color: skin.muted,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _ownFocus.dispose();
    _revision.dispose();
    super.dispose();
  }
}
