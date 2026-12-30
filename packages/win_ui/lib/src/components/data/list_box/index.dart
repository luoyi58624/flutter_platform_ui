import 'dart:collection';
import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show InputState, SelectOption;
import 'package:core_widgets/cores.dart'
    show Div, PointerEventDetails, Scroll, ScrollState, VirtualGrid, VirtualList, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';

import '../../form/input/index.dart';
import '../../layout/scroll_frame/index.dart';
import '../../skin/index.dart';
import '../../form/toggle/index.dart';

part 'drag_list_box.dart';
part 'simple_combo.dart';

/// 单选、资源管理器式扩展选择，或独立的复选标记。
enum WinListMode { single, extended, checked }

/// 供 [WinListBox]、[WinGridView] 使用的按需选项。只读，不会为未访问的行分配对象。
///
/// [itemAt] 应可重复调用，不做 I/O；[indexOfValue] 根据唯一业务值返回下标，找不到时返回 null。
/// 数据顺序变化时传入新的数据源。保留可见项的元素和焦点不需要先遍历全部数据。
/// 全选、范围选择仍按实际选区大小读取条目。
final class WinListSource<T extends Object>({
  required final int itemCount,
  required final SelectOption<T> Function(int index) itemAt,
  required final int? Function(T value) indexOfValue,

  /// 可选的前缀索引。传入小写前缀和首个候选下标，支持回绕；未提供时逐项搜索。
  final int? Function(String prefix, int start)? findPrefix,
}) extends ListBase<SelectOption<T>> {
  this : assert(itemCount >= 0);

  @override
  int get length => itemCount;

  @override
  SelectOption<T> operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return itemAt(index);
  }

  @override
  set length(int value) => throw UnsupportedError('只读选项数据源');

  @override
  void operator []=(int index, SelectOption<T> value) => throw UnsupportedError('只读选项数据源');

  int? _find(Key key) {
    if (key is! ValueKey<T>) return null;
    final index = indexOfValue(key.value);
    return index != null && index >= 0 && index < length ? index : null;
  }
}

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

  /// 按 Enter 或双击时激活当前项。双击在第二次按下时触发，不重复选择或起拖。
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

/// 按视口宽度分列的虚拟图标视图。与 [WinListBox] 共用选择锚点、禁用和增量搜索，
/// 在重排、换列或字号变化后按业务值恢复键盘位置。放入有界区域即可。
///
/// [itemBuilder] 只创建可见区域附近的内容。手势、焦点和语义由网格管理；
/// 为自定义图片提供 [SelectOption.searchText] 可以同时支持快捷搜索及读屏。
class WinGridView<T extends Object> extends WinListBox<T> {
  const WinGridView({
    super.key,
    required super.options,
    required super.selected,
    required super.onChanged,
    required this.itemBuilder,
    this.minItemWidth = 96,
    double itemHeight = 84,
    super.autofocus,
    super.focusNode,
    super.mode,
    super.onActivate,
    super.semanticLabel,
  }) : assert(minItemWidth > 0 && minItemWidth < double.infinity),
       super(rowHeight: itemHeight);

  /// 视口不足一列时允许缩到剩余宽度；其余情况等分剩余空间。
  final double minItemWidth;
  final Widget Function(BuildContext context, SelectOption<T> item) itemBuilder;
}

class _ListBoxState<T extends Object> extends State<WinListBox<T>> {
  final _scroll = GlobalKey<ScrollState>();
  FocusNode? _local;
  FocusNode get _focus => widget.focusNode ?? (_local ??= FocusNode());
  bool get _enabled => widget.onChanged != null;
  bool get _checked => widget.mode == .checked;
  bool get _simple => widget is _ComboList;
  void Function(int, int)? get _moveRow => null;
  List<SelectOption<T>> get _items => widget.options;
  WinListSource<T>? get _source => _items is WinListSource<T> ? _items as WinListSource<T> : null;

  int _cursor = -1, _anchor = -1;
  int _columns = 1;
  double _height = 0;
  Widget? _rows;
  bool _active = false, _pending = false;
  String _prefix = '';
  Duration? _lastTyped;

  @override
  void initState() {
    super.initState();
    _resetCursor();
  }

  /// 稀疏选区只查已选值；大选区仍从第一项开始找，避免全选时反复查表。
  int _firstSelected() {
    final values = widget.selected;
    if (values.isEmpty) return -1;
    final source = _source;
    if (source == null || values.length > source.length ~/ 2) {
      return _items.indexWhere((e) => !e.disabled && values.contains(e.value));
    }
    var first = source.length;
    for (final value in values) {
      final i = source.indexOfValue(value);
      if (i != null && i >= 0 && i < first && !source[i].disabled) first = i;
    }
    return first == source.length ? -1 : first;
  }

  void _resetCursor() {
    final previous = _cursor;
    _cursor = _firstSelected();
    if (_cursor < 0) _cursor = _items.indexWhere((e) => !e.disabled);
    _anchor = _cursor;
    if (_cursor >= 0 && (_cursor > 0 || previous > 0)) _afterLayout(start: _simple && _height == 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rows = null;
  }

  @override
  void didUpdateWidget(WinListBox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 只在内部移动光标时复用视口。外部选区、数据和构建器更新均按新配置重建。
    _rows = null;
    // 单选的外部跳转即使仍有键盘焦点也要同步光标。扩展选择的 Ctrl 移动则不能重置锚点。
    final changed = (!_active || widget.mode == .single) && !setEquals(oldWidget.selected, widget.selected);
    if (widget.mode != oldWidget.mode ||
        (changed &&
            (!_active ||
                _cursor < 0 ||
                _cursor >= _items.length ||
                !widget.selected.contains(_items[_cursor].value)))) {
      _resetCursor();
      return;
    }
    if (!identical(oldWidget.options, _items)) {
      // 原行仍在原位时不遍历全表。只有发生过滤/重排时才按业务值恢复。
      int locate(int i) {
        if (i < 0 || i >= oldWidget.options.length) return -1;
        final value = oldWidget.options[i].value;
        if (i < _items.length) {
          final next = _items[i];
          if (next.value == value) return next.disabled ? -1 : i;
        }
        final source = _source;
        if (source != null) {
          final at = source.indexOfValue(value);
          return at != null && at >= 0 && at < source.length && !source[at].disabled ? at : -1;
        }
        return _items.indexWhere((e) => e.value == value && !e.disabled);
      }

      final current = locate(_cursor);
      final start = _anchor == _cursor ? current : locate(_anchor);
      if (current < 0) {
        _resetCursor();
      } else {
        if (current != _cursor) _afterLayout();
        _cursor = current;
        _anchor = start < 0 ? current : start;
      }
    }
  }

  @override
  void dispose() {
    _local?.dispose();
    super.dispose();
  }

  /// 变更字号、更换数据和初次挂载要等新的滚动范围就绪；连续键盘移动则立即定位。
  void _afterLayout({bool start = false}) {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted) _reveal(start: start);
    });
  }

  void _reveal({bool start = false}) {
    if (_cursor < 0 || _scroll.currentState == null || !_scroll.currentState!.hasDimensions) return;
    final p = _scroll.currentState!;
    final top = (_cursor ~/ _columns) * _height;
    final bottom = top + _height - p.viewportDimension;
    // 常开组合框首次展示时将当前值排在顶部，后续方向键只滚动必要的距离。
    if (start || top < p.offset || bottom > p.offset) {
      p.jumpTo((start || top < p.offset ? top : bottom).clamp(0, p.maxScrollExtent));
    }
  }

  void _commit(Set<T> next) {
    if (_simple || !setEquals(next, widget.selected)) widget.onChanged?.call(next);
  }

  /// 单击与键盘共用选择规则。锚点不随 Shift 伸缩而移动，禁用行不能被加入选区。
  void _select(int index, {bool move = false, bool control = false, bool shift = false}) {
    if (!_enabled || index < 0 || index >= _items.length) return;
    final item = _items[index];
    if (item.disabled) return;
    final range = shift && widget.mode == .extended && _anchor >= 0;
    if (!range && !(move && control)) _anchor = index;
    if (_cursor != index) setState(() => _cursor = index);
    _reveal();
    if (move && (_checked || (control && !range))) return;
    final value = item.value;
    if (range) {
      final next = control ? {...widget.selected} : <T>{};
      final first = math.min(index, _anchor);
      final last = math.max(index, _anchor);
      for (var i = first; i <= last; i++) {
        final item = _items[i];
        if (!item.disabled) next.add(item.value);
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
    final start = (_cursor + (more ? 0 : 1)) % _items.length;
    if (_source?.findPrefix case final search?) {
      final index = search(_prefix, start);
      if (index != null && index >= 0 && index < _items.length && !_items[index].disabled) return index;
      _prefix = '';
      return -1;
    }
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
    final rows = _scroll.currentState != null
        ? math.max(1, (_scroll.currentState!.viewportDimension / _height).floor() - 1)
        : 1;
    final page = _columns * rows;
    if (widget is WinGridView<T> && (key == .arrowRight || key == .arrowLeft)) {
      final forward = (key == .arrowRight) != (Directionality.of(context) == .rtl);
      _navigate(_cursor + (forward ? 1 : -1), forward ? 1 : -1, control, keys.isShiftPressed);
      return .handled;
    }
    final (target, step) = switch (key) {
      .home => (0, 1),
      .end => (last, -1),
      .arrowUp => (_cursor - _columns, -_columns),
      .arrowDown => (_cursor + _columns, _columns),
      .pageUp => (math.max(0, _cursor - page), -1),
      .pageDown => (math.min(last, _cursor + page), 1),
      _ => (control ? -1 : _typeAhead(event), 0),
    };
    if (step == 0 && target < 0) return .ignored;
    _navigate(target, step, control, keys.isShiftPressed);
    return .handled;
  }

  /// 纵向移动跳过同列禁用格。末行不足一列时，向下取该行最后一个可用项。
  void _navigate(int target, int step, bool control, bool shift) {
    if (step != 0) _prefix = '';
    var index = target;
    final last = _items.length - 1;
    while (index >= 0 && index <= last && _items[index].disabled && step != 0) {
      index += step;
    }
    if (index > last && step > 1 && index ~/ step == last ~/ step) {
      index = last;
      while (index >= 0 && index ~/ step == last ~/ step && _items[index].disabled) {
        index--;
      }
      if (index < 0 || index ~/ step != last ~/ step) return;
    }
    _select(index, move: true, control: control, shift: shift);
  }

  void _click(int index) {
    final keys = HardwareKeyboard.instance;
    _focus.requestFocus();
    _select(index, control: keys.isControlPressed, shift: keys.isShiftPressed);
  }

  Widget _row(int index, ControlSkin s, [WinGridView<T>? grid]) {
    final item = _items[index];
    // 订阅落在单行，不让虚拟列表的共享 builder 重新读取整窗数据。
    return Builder(
      key: _SlotKey<T>(item.value),
      builder: (context) {
        context.dependOnInheritedWidgetOfExactType<_ListCursor>(aspect: item.value);
        return _buildRow(index, item, s, grid);
      },
    );
  }

  Widget _buildRow(int index, SelectOption<T> item, ControlSkin s, WinGridView<T>? grid) {
    final enabled = _enabled && !item.disabled;
    final selected = widget.selected.contains(item.value);
    final current = _active && index == _cursor;
    final highlighted = _checked ? current : selected;
    final filled = highlighted && (_active || s.contrast || _simple);
    final color = !enabled ? s.disabledInk : (filled ? s.onAccent : s.controlInk);
    final open = widget.onActivate;
    final caption = item.label ?? item.text;
    final move = enabled ? _moveRow : null;
    return Div(
      key: ValueKey<T>(item.value),
      selected: selected,
      disabled: !enabled,
      semantics: move == null
          ? .new(
              container: true,
              label: item.text,
              enabled: enabled,
              selected: _checked ? null : selected,
              checked: _checked ? selected : null,
              onTap: enabled ? () => _click(index) : null,
            )
          : .new(
              container: true,
              properties: .new(
                label: item.text,
                enabled: true,
                selected: selected,
                onTap: () => _click(index),
                value: '第 ${index + 1} 项，共 ${_items.length} 项',
                increasedValue: index == _items.length - 1 ? null : '第 ${index + 2} 项',
                decreasedValue: index == 0 ? null : '第 $index 项',
                onIncrease: index == _items.length - 1 ? null : () => move(index, index + 1),
                onDecrease: index == 0 ? null : () => move(index, index - 1),
              ),
            ),
      event: !enabled
          ? null
          : .new(
              config: open == null ? null : const .new(ignoreDoubleTapDelay: true),
              onTap: (e) {
                e.stopPropagation();
                _click(index);
              },
              onDoubleTapDown: open == null
                  ? null
                  : (e) {
                      e.stopPropagation();
                      // 拖动列表的视口已收到原始按下，激活时一并取消它的排序候选。
                      if (e.eagerGesture(cancelSelfTap: true)) open(item.value);
                    },
            ),
      style: .new(
        height: _height,
        alignment: grid == null ? AlignmentDirectional.centerStart : Alignment.center,
        padding: grid == null ? .symmetric(horizontal: _simple ? 1 : 5) : .zero,
        options: const .new(snapDecoration: true, isAntiAlias: false, physicalPixels: true),
        userSelect: .none,
        cursor: SystemMouseCursors.basic,
        bgColor: highlighted ? (filled ? s.accent : s.downFill) : null,
        onHover: enabled && !highlighted ? .new(bgColor: s.hotFill) : null,
        color: color,
        iconColor: color,
        outline: current ? .new(outlineColor: color, outlineStyle: .dotted, outlineOffset: -1, outlineWidth: 1) : null,
      ),
      child: ExcludeFocus(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: grid != null && !_checked
                ? Builder(builder: (context) => grid.itemBuilder(context, item))
                : Row(
                    spacing: 6,
                    children: [
                      if (_checked) WinCheckbox(value: selected, disabled: !enabled),
                      if (grid == null && item.leading != null) Div(child: item.leading),
                      Expanded(
                        child: grid != null
                            ? Builder(builder: (context) => grid.itemBuilder(context, item))
                            : caption is Widget
                            ? caption
                            : Text('$caption', style: const .new(maxLines: 1, textOverflow: .ellipsis)),
                      ),
                      if (grid == null && item.trailing != null) Div(child: item.trailing),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// 内侧约束已经扣除固定滚动条。按实际列宽计算行数，不在屏幕外测量图标。
  Widget _grid(WinGridView<T> grid, ControlSkin skin) => LayoutBuilder(
    builder: (context, box) {
      final columns = math.max(1, (box.maxWidth / grid.minItemWidth).floor());
      if (columns != _columns) {
        _columns = columns;
        if (_cursor >= 0) _afterLayout();
      }
      return Scroll(
        keepOffset: false,
        key: _scroll,
        semanticChildCount: _items.length,
        children: [
          VirtualGrid.builder(
            itemCount: _items.length,
            crossAxisCount: columns,
            findChildIndexCallback: _source?._find,
            mainAxisExtent: _height,
            addAutomaticKeepAlives: false,
            itemBuilder: (context, index) => _row(index, skin, grid),
          ),
        ],
      );
    },
  );

  Widget _linear(ControlSkin skin) => Scroll(
    keepOffset: false,
    key: _scroll,
    semanticChildCount: _items.length,
    children: [
      VirtualList.builder(
        itemCount: _items.length,
        itemExtent: _height,
        findChildIndexCallback: _source?._find,
        addAutomaticKeepAlives: false,
        itemBuilder: (context, i) => _row(i, skin),
      ),
    ],
  );

  void _focusChanged(bool active) {
    if (mounted && _active != active) {
      setState(() => _active = active);
      if (active) _reveal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ControlSkin.of(context);
    final height = math.max(
      widget.rowHeight ?? (s.fluent ? 36.0 : 22.0),
      MediaQuery.textScalerOf(context).scale(s.controlFontSize) * 1.3 + (_simple ? 0 : 5),
    );
    if (_height != height && _height != 0) _afterLayout();
    _height = height;
    return Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      canRequestFocus: _enabled && _cursor >= 0,
      onFocusChange: _focusChanged,
      onKeyEvent: _key,
      child: Div(
        semantics: .new(container: true, label: widget.semanticLabel, enabled: _enabled),
        style: .new(
          options: ControlSkin.nativeEdges,
          bgColor: s.paper,
          border: .all(borderColor: _active ? s.hotEdge : s.editEdge),
          fontSize: s.controlFontSize,
          lineHeight: 1.3,
        ),
        child: _ListCursor(
          value: _active && _cursor >= 0 && _cursor < _items.length ? _items[_cursor].value : null,
          child: _rows ??= WinScrollFrame(
            verticalStep: _height,
            fixedTracks: _simple ? const {.vertical} : const {},
            child: widget is WinGridView<T> ? _grid(widget as WinGridView<T>, s) : _linear(s),
          ),
        ),
      ),
    );
  }
}

/// 虚拟槽位与行内 Div 保留各自的业务键，重排时仍按值迁移。
class _SlotKey<T extends Object> extends ValueKey<T> {
  const _SlotKey(super.value);
}

/// Ctrl 移动或复选列表导航只影响新旧行，得失焦还需刷新选区配色。
class _ListCursor extends InheritedModel<Object> {
  const _ListCursor({required this.value, required super.child});

  final Object? value;

  /// 视口本身更新时，虚拟列表会重新传入当前行数据，无需再唤醒旧行。
  @override
  bool updateShouldNotify(_ListCursor oldWidget) => identical(child, oldWidget.child) && value != oldWidget.value;

  @override
  bool updateShouldNotifyDependent(_ListCursor oldWidget, Set<Object> dependencies) =>
      value == null ||
      oldWidget.value == null ||
      dependencies.contains(value) ||
      dependencies.contains(oldWidget.value);
}
