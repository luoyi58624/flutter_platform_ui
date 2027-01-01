import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show InputState, SelectOption, Input;
import 'package:core_widgets/cores.dart'
    show Div, Scroll, ScrollState, VirtualList, KeepFocusScope, Popup, PopupPlacement, PopupState, StopPropagation;
import 'package:core_widgets/style.dart' as core show Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../input/index.dart';
import '../../data/list_box/index.dart' show WinListSource;
import '../../data/selection_item/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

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

  /// 返回当前查询的候选。大列表可返回 [WinListSource]，刷新时按业务值索引恢复高亮。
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
  FocusNode? _ownFocus;
  final _scroll = GlobalKey<ScrollState>();
  final _revision = ValueNotifier(0);
  List<SelectOption<T>> _items = const [];
  // 同时记住业务值，避免原列表换序后按旧下标提交另一条建议。
  final _highlight = ValueNotifier<({int index, T value})?>(null);
  int get _index => _highlight.value?.index ?? -1;
  bool _all = false, _filling = false;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: '搜索框'));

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
    final previous = keep ? _highlight.value?.value : null;
    _all = all;
    _items = widget.suggestions!(all ? '' : query);
    final index = previous == null ? -1 : _locate(previous);
    _highlight.value = index < 0 || previous == null ? null : (index: index, value: previous);
    if (_items.isEmpty) {
      close();
      return;
    }
    if (!isOpen) _popup.currentState?.open();
    _revision.value++;
    if (_scroll.currentState case final scroll? when !keep && scroll.offset != 0) scroll.jumpTo(0);
  }

  /// 按需数据源已有反查索引，不遍历窗口外的建议。索引过期或该项已禁用时取消高亮。
  int _locate(T value) {
    final items = _items;
    if (items is! WinListSource<T>) return items.indexWhere((o) => !o.disabled && o.value == value);
    final i = items.indexOfValue(value);
    if (i == null || i < 0 || i >= items.length) return -1;
    final option = items[i];
    return !option.disabled && option.value == value ? i : -1;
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
    final active = _highlight.value;
    if (!raw && isOpen && active != null) {
      _choose(active.index, active.value);
      return;
    }
    close();
    widget.onSubmitted?.call(text);
  }

  /// 按当前行号取一次最新候选。按需列表每次读取可以返回新对象，不能用实例查找整列。
  void _choose(int index, T expected) {
    if (!isOpen || widget.disabled || _composing || index < 0 || index >= _items.length) return;
    final option = _items[index];
    if (option.disabled || option.value != expected) return;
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
    } else if (widget.onSelected == null) {
      return widget.onSubmitted?.call(option.text);
    }
    widget.onSelected?.call(option.value);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_composing || widget.disabled || event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final mods = HardwareKeyboard.instance;
    final history = mods.isAltPressed ? key == .arrowDown || key == .arrowUp : key == .f4;
    if (widget.historyMode && event is KeyDownEvent && history) {
      _toggleHistory();
      return .handled;
    }
    // 物理键盘选择建议并未完成本轮编辑，不能让搜索动作再提交一次或结束输入会话。
    if (isOpen && _index >= 0 && (key == .enter || key == .numpadEnter)) {
      if (event is KeyDownEvent) _submit();
      return .handled;
    }
    if (key == .escape && isOpen) {
      close();
      return .handled;
    }
    if (key == .tab) close();
    final forward = key == .arrowDown;
    if (!forward && key != .arrowUp) return .ignored;
    if (mods.isShiftPressed || mods.isControlPressed || mods.isAltPressed || mods.isMetaPressed) return .ignored;
    if (!isOpen) _show(text, all: widget.historyMode);
    if (!isOpen || _items.isEmpty) return .ignored;
    final origin = _index == -1 && !forward ? 0 : _index;
    for (int step = 1; step <= _items.length; ++step) {
      final next = (origin + (forward ? step : -step)) % _items.length;
      final option = _items[next];
      if (option.disabled) continue;
      _highlight.value = (index: next, value: option.value);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final p = _scroll.currentState;
        if (!mounted || !isOpen || _index < 0 || p == null || !p.hasDimensions) return;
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
        builder: (_, box) => Div(
          style: .new(
            width: box.minWidth,
            height: math.min(widget.maxHeight, extent * options.length + 2 * line),
            bgColor: skin.paper,
            boxShadow: const [.new(color: .new(0x26000000), blurRadius: 10, offset: .new(0, 4))],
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
                keepOffset: false,
                children: [
                  VirtualList.builder(
                    itemExtent: extent,
                    itemCount: options.length,
                    itemBuilder: (_, i) => _suggestion(options, i, skin, box.minWidth),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// 高亮仅切换选择面，惰性候选的文字和图标不随方向键反复求值。
  Widget _suggestion(List<SelectOption<T>> options, int index, ControlSkin skin, double width) {
    final item = options[index];
    final content = Div(
      style: .new(
        alignment: AlignmentDirectional.centerStart,
        color: item.disabled ? skin.muted : skin.ink,
        fontSize: widget.historyMode ? 13 : 14,
        padding: .symmetric(horizontal: widget.historyMode ? 5 : 12),
      ),
      child: Row(
        spacing: 8,
        children: [
          if (item.leading != null && width >= 98)
            Div(
              style: const .new(width: 22, alignment: .center, margin: EdgeInsetsDirectional.only(end: 2)),
              child: item.leading,
            ),
          Expanded(
            child: Div(
              style: const .new(maxLines: 1, textOverflow: .ellipsis),
              child: item.label ?? item.text,
            ),
          ),
          // 短说明使用自然宽度，不和主标签平分剩余空间。
          if (item.trailing != null && width >= 180)
            Div(
              style: .new(
                maxWidth: (width - 56) / 3,
                color: skin.muted,
                fontSize: 12,
                maxLines: 1,
                textOverflow: .ellipsis,
              ),
              child: item.trailing,
            ),
        ],
      ),
    );
    if (item.disabled) return Div(semantics: const .new(enabled: false), child: content);
    WinSelectionItem row(bool selected) => .new(
      key: ValueKey(item.value),
      semanticLabel: item.text,
      selected: selected,
      onSelect: () {
        // 换查询时旧行作废；同一列表原地换序则由 _choose 再核对业务值。
        if (identical(options, _items)) _choose(index, item.value);
      },
      child: content,
    );
    return ValueListenableBuilder(
      valueListenable: _highlight,
      child: row(false),
      builder: (_, active, child) => index == active?.index ? row(true) : child!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final history = widget.historyMode;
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
              onOpenChanged: (opened) {
                if (!opened) _highlight.value = null;
              },
              popupBuilder: (_, child) => TapRegion(groupId: group, child: child),
              builder: _list,
              child: Input(
                key: _field,
                modelValue: widget.modelValue,
                value: widget.value,
                focusNode: _focus,
                autofocus: widget.autofocus,
                disabled: widget.disabled,
                themeData: WinInputThemeData(
                  clearable: !history,
                  suffix: StopPropagation(
                    child: WinCommandButton(
                      tooltip: history ? '显示历史记录' : widget.searchLabel,
                      style: const .new(width: 22, height: 22),
                      onPressed: widget.disabled
                          ? null
                          : history
                          ? _toggleHistory
                          : () => _submit(raw: true),
                      child: WinIcon(history ? .down : .search, size: history ? 11 : 14, color: skin.muted),
                    ),
                  ),
                ),
                placeholder: widget.placeholder,
                style: history
                    ? const core.Style(padding: EdgeInsetsDirectional.only(start: 5)).merge(widget.style)
                    : widget.style,
                inputConfiguration: history ? null : const .new(inputAction: .search),
                onBlur: (_) => close(),
                onPressed: (_) {
                  if (!history && !isOpen && !_composing) _show(text);
                },
                onKeyEvent: _key,
                onChanged: (value) {
                  if (!_filling) _show(value);
                  widget.onChanged?.call(value);
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _ownFocus?.dispose();
    _revision.dispose();
    _highlight.dispose();
    super.dispose();
  }
}
