import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show SelectOption;
import 'package:core_widgets/cores.dart' show Div, Scroll, SliverList, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';

import 'scroll_frame.dart';
import 'skin.dart';
import 'toggle.dart';

/// 单选、资源管理器式扩展选择，或独立的复选标记。
enum WinListMode { single, extended, checked }

/// 支持键盘和增量搜索的 Windows 列表框。只挂载视口附近的行。
///
/// [options] 按唯一业务值标识，修改顺序时传入新列表。外层负责保存 [selected]。
/// 扩展选择支持 Ctrl 切换、Shift 连选、Ctrl+A。复选模式方向键只移动焦点，空格切换。
class const WinListBox<T extends Object>({
  super.key,
  required final List<SelectOption<T>> options,
  required final Set<T> selected,
  required final ValueChanged<Set<T>>? onChanged,
  final WinListMode mode = .single,
  final ValueChanged<T>? onActivate,
  final String? semanticLabel,
  final FocusNode? focusNode,
  final bool autofocus = false,
  final double? rowHeight,
}) extends StatefulWidget {
  this : assert(rowHeight == null || (rowHeight > 0 && rowHeight < double.infinity));

  @override
  State<WinListBox<T>> createState() => _ListBoxState<T>();
}

class _ListBoxState<T extends Object> extends State<WinListBox<T>> {
  final _scroll = ScrollController(keepScrollOffset: false);
  FocusNode? _local;
  FocusNode get _focus => widget.focusNode ?? (_local ??= FocusNode());
  bool get _enabled => widget.onChanged != null;
  bool get _checked => widget.mode == .checked;
  List<SelectOption<T>> get _items => widget.options;

  int _cursor = -1, _anchor = -1;
  double _height = 0;
  bool _active = false, _pending = false;
  String _prefix = '';
  Duration? _lastTyped;

  @override
  void initState() {
    super.initState();
    _resetCursor();
  }

  void _resetCursor() {
    _cursor = widget.selected.isEmpty ? -1 : _items.indexWhere((e) => !e.disabled && widget.selected.contains(e.value));
    if (_cursor < 0) _cursor = _items.indexWhere((e) => !e.disabled);
    _anchor = _cursor;
    if (_cursor > 0) _afterLayout();
  }

  @override
  void didUpdateWidget(WinListBox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.options, _items) || oldWidget.mode != widget.mode) {
      // 原行仍在原位时不遍历全表。只有发生过滤/重排时才按业务值恢复。
      int locate(int i) {
        if (i < 0 || i >= oldWidget.options.length) return -1;
        final value = oldWidget.options[i].value;
        if (i < _items.length && _items[i].value == value && !_items[i].disabled) return i;
        return _items.indexWhere((e) => e.value == value && !e.disabled);
      }

      final current = locate(_cursor);
      final start = locate(_anchor);
      if (current < 0) {
        _resetCursor();
      } else {
        if (current != _cursor) _afterLayout();
        _cursor = current;
        _anchor = start < 0 ? current : start;
      }
    }
    if (!_active && !setEquals(oldWidget.selected, widget.selected)) _resetCursor();
  }

  @override
  void dispose() {
    _local?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 变更字号、更换数据和初次挂载要等新的滚动范围就绪；连续键盘移动则立即定位。
  void _afterLayout() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted) _reveal();
    });
  }

  void _reveal() {
    if (_cursor < 0 || !_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final top = _cursor * _height;
    final bottom = top + _height - p.viewportDimension;
    if (top < p.pixels || bottom > p.pixels) {
      _scroll.jumpTo((top < p.pixels ? top : bottom).clamp(0, p.maxScrollExtent));
    }
  }

  void _commit(Set<T> next) {
    if (!setEquals(next, widget.selected)) widget.onChanged?.call(next);
  }

  /// 单击与键盘共用选择规则。锚点不随 Shift 伸缩而移动，禁用行不能被加入选区。
  void _select(int index, {bool move = false, bool control = false, bool shift = false}) {
    if (!_enabled || index < 0 || index >= _items.length || _items[index].disabled) return;
    final range = shift && widget.mode == .extended && _anchor >= 0;
    if (!range && !(move && control)) _anchor = index;
    if (_cursor != index) setState(() => _cursor = index);
    _reveal();
    if (move && (_checked || (control && !range))) return;
    final value = _items[index].value;
    if (range) {
      final next = control ? {...widget.selected} : <T>{};
      final first = math.min(index, _anchor);
      final last = math.max(index, _anchor);
      for (var i = first; i <= last; i++) {
        if (!_items[i].disabled) next.add(_items[i].value);
      }
      _commit(next);
    } else if (_checked || (control && widget.mode == .extended)) {
      final next = {...widget.selected};
      if (!next.remove(value)) next.add(value);
      _commit(next);
    } else {
      _commit({value});
    }
  }

  /// 不保活定时器。重复同一首字母在同名前缀之间循环，快速连续输入匹配整个前缀。
  int _typeAhead(KeyEvent event) {
    final key = event.character?.toLowerCase();
    if (key == null || key.trim().isEmpty || key.codeUnitAt(0) < 32) return -1;
    final time = _lastTyped;
    _lastTyped = event.timeStamp;
    final more = time != null && event.timeStamp - time < const Duration(seconds: 1) && key != _prefix;
    _prefix = more ? '$_prefix$key' : key;
    final start = _cursor + (more ? 0 : 1);
    for (var i = 0; i < _items.length; i++) {
      final index = (start + i) % _items.length;
      final item = _items[index];
      if (!item.disabled && item.text.toLowerCase().startsWith(_prefix)) return index;
    }
    _prefix = '';
    return -1;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!_enabled || event is KeyUpEvent || _cursor < 0) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isAltPressed || keys.isMetaPressed) return .ignored;
    final key = event.logicalKey;
    final control = keys.isControlPressed;
    if (key == .keyA && control && widget.mode != .single) {
      if (event is KeyDownEvent) {
        _commit({
          for (final item in _items)
            if (!item.disabled || widget.selected.contains(item.value)) item.value,
        });
      }
      return .handled;
    }
    if (key == .enter || key == .numpadEnter) {
      if (widget.onActivate == null) return .ignored;
      if (event is KeyDownEvent) widget.onActivate!(_items[_cursor].value);
      return .handled;
    }
    if (key == .space) {
      if (event is KeyDownEvent) _select(_cursor, control: control, shift: keys.isShiftPressed);
      return .handled;
    }
    final last = _items.length - 1;
    final page = _scroll.hasClients ? math.max(1, (_scroll.position.viewportDimension / _height).floor() - 1) : 1;
    final (target, step) = switch (key) {
      .home => (0, 1),
      .end => (last, -1),
      .arrowUp => (_cursor - 1, -1),
      .arrowDown => (_cursor + 1, 1),
      .pageUp => (math.max(0, _cursor - page), -1),
      .pageDown => (math.min(last, _cursor + page), 1),
      _ => (control ? -1 : _typeAhead(event), 0),
    };
    if (step == 0 && target < 0) return .ignored;
    if (step != 0) _prefix = '';
    var index = target;
    while (index >= 0 && index <= last && _items[index].disabled && step != 0) {
      index += step;
    }
    _select(index, move: true, control: control, shift: keys.isShiftPressed);
    return .handled;
  }

  void _click(int index) {
    final keys = HardwareKeyboard.instance;
    _focus.requestFocus();
    _select(index, control: keys.isControlPressed, shift: keys.isShiftPressed);
  }

  Widget _row(int index, ControlSkin s) {
    final item = _items[index];
    final enabled = _enabled && !item.disabled;
    final selected = widget.selected.contains(item.value);
    final current = _active && index == _cursor;
    final highlighted = _checked ? current : selected;
    final filled = highlighted && (_active || s.contrast);
    final color = !enabled ? s.disabledInk : (filled ? s.onAccent : s.controlInk);
    final open = widget.onActivate;
    final caption = item.label ?? item.text;
    return Div(
      key: ValueKey<T>(item.value),
      selected: selected,
      disabled: !enabled,
      semantics: .new(
        container: true,
        label: item.text,
        enabled: enabled,
        selected: _checked ? null : selected,
        checked: _checked ? selected : null,
        onTap: enabled ? () => _click(index) : null,
      ),
      event: !enabled
          ? null
          : .new(
              config: open == null ? null : const .new(ignoreDoubleTapDelay: true),
              onTap: (e) {
                e.stopPropagation();
                if (open == null || e.tapCount <= 1) _click(index);
              },
              onDoubleTap: open == null
                  ? null
                  : (e) {
                      e.stopPropagation();
                      open(item.value);
                    },
            ),
      style: .new(
        height: _height,
        alignment: AlignmentDirectional.centerStart,
        padding: const .symmetric(horizontal: 5),
        options: const .new(isAntiAlias: false, physicalPixels: true),
        userSelect: .none,
        cursor: SystemMouseCursors.basic,
        bgColor: highlighted ? (filled ? s.accent : s.downFill) : null,
        onHover: enabled && !highlighted ? .new(bgColor: s.hotFill) : null,
        color: color,
        iconColor: color,
        outline: current ? .new(outlineColor: color, outlineStyle: .dotted, outlineOffset: -1, outlineWidth: 1) : null,
      ),
      child: ExcludeFocus(
        child: Div(
          semantics: .new(exclude: true),
          style: const .new(pointerEvents: .none),
          child: Row(
            spacing: 6,
            children: [
              if (_checked) WinCheckbox(value: selected, disabled: !enabled),
              if (item.leading case final leading?) Div(child: leading),
              Expanded(
                child: caption is Widget
                    ? caption
                    : Text('$caption', style: const .new(maxLines: 1, textOverflow: .ellipsis)),
              ),
              if (item.trailing case final trailing?) Div(child: trailing),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ControlSkin.of(context);
    final height = math.max(
      widget.rowHeight ?? (s.fluent ? 36.0 : 22.0),
      MediaQuery.textScalerOf(context).scale(s.controlFontSize) * 1.3 + 5,
    );
    if (_height != height && _height != 0) _afterLayout();
    _height = height;
    return Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      canRequestFocus: _enabled && _cursor >= 0,
      onFocusChange: (active) {
        if (mounted && _active != active) {
          setState(() => _active = active);
          if (active) _reveal();
        }
      },
      onKeyEvent: _key,
      child: Div(
        semantics: .new(container: true, label: widget.semanticLabel, enabled: _enabled),
        style: .new(
          options: ControlSkin.nativeEdges,
          bgColor: s.paper,
          border: .all(borderColor: _active ? s.hotEdge : s.editEdge),
          fontFamily: s.controlFamily,
          fontSize: s.controlFontSize,
          lineHeight: 1.3,
        ),
        child: WinScrollFrame(
          verticalStep: _height,
          child: Scroll.sliver(
            controller: _scroll,
            semanticChildCount: _items.length,
            slivers: [
              SliverList.builder(
                itemCount: _items.length,
                stretch: true,
                addAutomaticKeepAlives: false,
                itemBuilder: (context, i) => _row(i, s),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
