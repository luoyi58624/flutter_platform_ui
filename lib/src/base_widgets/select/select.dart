import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';

import '../../components/index.dart' show ComponentProvider;
import '../../cores/div/index.dart';
import '../../cores/form/index.dart';
import '../../cores/popup/index.dart';
import '../../cores/scroll/index.dart';
import '../../official_widgets.dart';
import '../../widgets/touch_action.dart';
import '../button.dart';
import '../checkbox/index.dart';
import '../input/index.dart';
import '../radio/index.dart';

/// 选择器的扁平候选项。业务值必须唯一且非空，空值留给单选清除操作。
@immutable
class const SelectOption<T extends Object>({
  /// 候选列表内唯一的业务值。
  required final T value,

  /// 显示文字或自定义内容，缺省显示 [value]。
  final Object? label,

  /// 选项前缀，优先于默认选中标记。
  final Object? leading,

  /// 选项尾部的辅助内容。
  final Object? trailing,

  /// 禁用时仍显示已有选择，但不能通过键盘、指针或读屏提交此项。
  final bool disabled = false,

  /// 自定义 label 为 Widget 时，用它提供过滤和读屏文字。
  final String? searchText,
}) {
  /// 搜索和默认读屏使用的纯文本，不把 Widget.toString 当作用户文字。
  String get text => searchText ?? (label is String || label is num ? '$label' : '$value');
}

/// 候选的业务选择与键盘高亮彼此独立；禁用还包含多选数量限制。
@immutable
class const SelectOptionState<T extends Object>({
  /// 当前候选。
  required final SelectOption<T> option,

  /// 过滤后的行号。
  required final int index,

  /// 业务模型是否已包含该值。
  required final bool selected,

  /// 正在由键盘或指针定位的候选，不代表已选择。
  required final bool active,

  /// 合并只读、禁用及数量限制后的交互状态。
  required final bool disabled,
});

/// 自定义触发器可复用状态提供的焦点、搜索模型与键盘入口，不另建选中值。
typedef SelectTriggerBuilder<T extends Object> = Widget Function(BuildContext context, SelectState<T> state);

/// 基础下拉选择。单/多选和表单分别复用 RadioGroup、CheckboxGroup。
/// 搜索只改变候选，不隐式提交业务值；选择、清除、外部模型同步沿用基础值契约。
class Select<T extends Object> extends StatefulWidget {
  const Select({
    super.key,
    required this.options,
    this.value,
    this.modelValue,
    this.onChanged,
    this.searchable = false,
    this.clearable = false,
    this.clearLabel = 'Clear',
    this.disabled = false,
    this.readOnly = false,
    this.focusNode,
    this.autofocus = false,
    this.placeholder = '',
    this.semanticLabel,
    this.emptyText = 'No options',
    this.filter,
    this.triggerBuilder,
    this.style,
    this.panelStyle,
    this.optionStyle,
    this.optionExtent = 48,
    this.menuMaxHeight = 320,
    this.menuWidth,
    this.placement,
    this.transition,
    this.onQueryChanged,
    this.onOpenChanged,
  }) : multiple = false,
       values = null,
       modelValues = null,
       onValuesChanged = null,
       min = null,
       max = null,
       assert(value == null || modelValue == null),
       assert(optionExtent > 0 && optionExtent < double.infinity),
       assert(menuMaxHeight > 0 && menuMaxHeight < double.infinity),
       assert(menuWidth == null || menuWidth > 0 && menuWidth < double.infinity);

  const Select.multi({
    super.key,
    required this.options,
    this.values,
    this.modelValues,
    this.onValuesChanged,
    this.min,
    this.max,
    this.searchable = false,
    this.clearable = false,
    this.clearLabel = 'Clear',
    this.disabled = false,
    this.readOnly = false,
    this.focusNode,
    this.autofocus = false,
    this.placeholder = '',
    this.semanticLabel,
    this.emptyText = 'No options',
    this.filter,
    this.triggerBuilder,
    this.style,
    this.panelStyle,
    this.optionStyle,
    this.optionExtent = 48,
    this.menuMaxHeight = 320,
    this.menuWidth,
    this.placement,
    this.transition,
    this.onQueryChanged,
    this.onOpenChanged,
  }) : multiple = true,
       value = null,
       modelValue = null,
       onChanged = null,
       assert(values == null || modelValues == null),
       assert(optionExtent > 0 && optionExtent < double.infinity),
       assert(menuMaxHeight > 0 && menuMaxHeight < double.infinity),
       assert(menuWidth == null || menuWidth > 0 && menuWidth < double.infinity),
       assert(min == null || min >= 0),
       assert(max == null || max >= 0),
       assert(min == null || max == null || min <= max);

  /// 不可原地修改的候选快照，value 必须唯一。
  final List<SelectOption<T>> options;

  /// 单选初值/双向模型及变化回调。null 表示未选择。
  final T? value;
  final ValueNotifier<T?>? modelValue;
  final ValueChanged<T?>? onChanged;

  /// 多选初值/双向模型及变化回调，不修改调用方列表。
  final List<T>? values;
  final ValueNotifier<List<T>>? modelValues;
  final ValueChanged<List<T>>? onValuesChanged;

  /// 由构造函数确定的选择模式。
  final bool multiple;

  /// 多选交互的数量门禁；程序改模型不受此限制。
  final int? min, max;

  /// 搜索框保持主焦点和输入法，面板不抢焦点。
  final bool searchable;

  /// 显示独立清除按钮，清除不会打开或切换弹层。
  final bool clearable;

  /// 清除按钮的读屏名称，未配置平台图标时也作为按钮文字。
  final String clearLabel;

  /// 禁用不能聚焦；只读可以聚焦但不可打开或改值。
  final bool disabled, readOnly;

  /// 外部焦点由调用方释放，未传时由选择器持有。
  final FocusNode? focusNode;

  /// 初次显示时请求触发器或搜索框的焦点。
  final bool autofocus;

  /// 空值显示文案和组合框读屏名称。
  final String placeholder;
  final String? semanticLabel;

  /// 搜索无结果时仍展示该文案，不改变选中值。
  final Object emptyText;

  /// 默认按候选 text 忽略大小写包含匹配。
  final bool Function(SelectOption<T> option, String query)? filter;

  /// 自定义触发器，使用 [SelectState] 的同一套值、搜索和焦点管理。
  final SelectTriggerBuilder<T>? triggerBuilder;

  /// 触发器、面板和选项的局部外观。
  final Style? style, panelStyle, optionStyle;

  /// 固定选项行高的下限；文字缩放时至少为 scale(24)+24。
  final double optionExtent;

  /// 面板高度上限；仍受安全视口与键盘避让限制。
  final double menuMaxHeight;

  /// 默认与触发器等宽，显式宽度仍被安全视口钳制。
  final double? menuWidth;

  /// 面板相对触发器的位置，默认沿阅读起始侧向下展开。
  final PopupPlacement? placement;

  /// 面板进退场动画，不影响选中值。
  final PopupTransition? transition;

  /// 用户修改搜索内容时通知；候选或模型刷新导致的回填不会触发。
  final ValueChanged<String>? onQueryChanged;

  /// 面板打开或关闭时通知。
  final ValueChanged<bool>? onOpenChanged;

  /// 品牌层只替换触发器，不复制值、搜索或键盘状态机。
  Widget buildTrigger(BuildContext context, SelectState<T> state) =>
      triggerBuilder?.call(context, state) ?? state.buildDefaultTrigger(context);

  /// 面板外壳不参与命令或焦点管理。
  Widget buildPanel(BuildContext context, Widget child) => Div(style: panelStyle, child: child);

  /// 行外观与行装饰独立于基础激活入口。
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) =>
      const Style(alignment: AlignmentDirectional.centerStart, userSelect: .none).merge(optionStyle);

  /// 装饰已经包含选择、键盘和语义的行，不要再创建激活入口。
  Widget decorateOption(BuildContext context, SelectOptionState<T> option, Div row) => row;

  /// 业务选中标记，默认放在对齐的前缀槽内，品牌可换成图标。
  Object? selectedMark(BuildContext context) => ComponentProvider.of(context).icons?.check;

  @override
  SelectState<T> createState() => SelectState<T>();
}

/// 选择器统一操作入口。自定义搜索器须把 searchInputKey、queryModel、triggerFocusNode
/// 和 handleKey 交给基础 Input，保证组字候选按键不触发选择。
class SelectState<T extends Object> extends State<Select<T>> {
  final _popup = GlobalKey<PopupState>();
  final _ownFocus = FocusNode(debugLabel: 'Select');
  final _revision = ValueNotifier(0);
  final _scroll = ScrollController();

  /// 当前搜索编辑器，用于识别输入法组字；由自定义搜索触发器原样使用。
  final searchInputKey = GlobalKey<InputState>();

  /// 搜索文字模型，外部同步不会被当作用户查询再次打开面板。
  final queryModel = ValueNotifier('');
  late FocusNode _attachedFocus;
  List<T> Function()? _read;
  void Function(T?)? _write;
  void Function(T)? _toggle;
  VoidCallback? _clearMulti;
  bool Function(T)? _limited;
  List<T>? _lastValues;
  late Map<T, SelectOption<T>> _optionsByValue;
  late bool _hasLeading;
  List<SelectOption<T>> _visible = const [];
  String _query = '', _typeahead = '';
  Timer? _typing;
  bool _open = false, _space = false, _syncingText = false, _panelQueued = false;
  int _active = -1;
  String? _error;

  /// 由选择器或调用方持有的同一主焦点。
  FocusNode get triggerFocusNode => widget.focusNode ?? _ownFocus;

  /// 当前面板是否打开。
  bool get isOpen => _open;

  /// 当前是否允许用户修改选择或打开面板。
  bool get enabled => !widget.disabled && !widget.readOnly;

  /// 是否应显示清除入口。
  bool get canClear => enabled && widget.clearable && values.isNotEmpty;

  /// 按模型顺序返回当前选择的不可变快照。
  List<T> get values => List<T>.unmodifiable(_read?.call() ?? const []);

  /// 单选值，多选时为第一个值。
  T? get value => values.firstOrNull;

  /// 当前单选项。外部值可能先于异步候选到达，此时返回 null。
  SelectOption<T>? get selectedOption => _optionsByValue[value];

  /// 按候选顺序返回已选且仍在当前列表中的选项。
  List<SelectOption<T>> get selectedOptions {
    final selected = values.toSet();
    return widget.options.where((o) => selected.contains(o.value)).toList(growable: false);
  }

  /// 按业务值顺序显示选中项；尚未加载的候选临时使用业务值。
  String get displayText => values.map((v) => _optionsByValue[v]?.text ?? '$v').join(', ');

  /// 当前搜索草稿，和关闭时显示的业务标签相互独立。
  String get query => _query;

  /// 当前表单项的校验消息。
  String? get validationError => _error;

  /// 过滤后的不可变候选列表。
  List<SelectOption<T>> get visibleOptions => _visible;

  /// 等待确认的键盘或指针候选，没有可用项时为 null。
  SelectOption<T>? get activeOption => _active >= 0 && _active < _visible.length ? _visible[_active] : null;

  @override
  void initState() {
    super.initState();
    _attachedFocus = triggerFocusNode..addListener(_focusChanged);
    _indexOptions();
    _filter();
  }

  void _focusChanged() {
    if (_attachedFocus.hasFocus) return;
    _space = false;
    // Focus 可以在布局阶段重新附着；关闭延后到帧末并复核，不能在子树构建中 setState。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_attachedFocus.hasFocus) close();
    });
  }

  @override
  void didUpdateWidget(Select<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (triggerFocusNode != _attachedFocus) {
      _attachedFocus.removeListener(_focusChanged);
      _attachedFocus = triggerFocusNode..addListener(_focusChanged);
    }
    if (!identical(oldWidget.options, widget.options)) _indexOptions();
    _filter();
    if (!enabled) close();
    _queuePanel();
  }

  /// 面板内行的禁用规则也供键盘与读屏使用，不只改变颜色。
  bool isOptionDisabled(SelectOption<T> option) =>
      !enabled || option.disabled || (_limited?.call(option.value) ?? false);

  /// 只在候选快照更换时建索引，避免每个选中值和每个可见行重复扫描所有候选。
  void _indexOptions() {
    _optionsByValue = {for (final option in widget.options) option.value: option};
    assert(_optionsByValue.length == widget.options.length, 'SelectOption.value 必须唯一');
    _hasLeading = widget.options.any((option) => option.leading != null);
  }

  /// 过滤保留仍可用的候选高亮，不把过滤结果自动提交为选中值。
  void _filter() {
    final previous = activeOption?.value;
    final query = _query.toLowerCase();
    _visible = List.unmodifiable(
      widget.options.where(
        (o) => query.isEmpty || (widget.filter?.call(o, _query) ?? o.text.toLowerCase().contains(query)),
      ),
    );
    _active = _visible.indexWhere((o) => o.value == previous && !isOptionDisabled(o));
    if (_active < 0) _resetActive();
  }

  void _resetActive({bool last = false}) {
    final selected = values.toSet();
    _active = _visible.indexWhere((o) => selected.contains(o.value) && !isOptionDisabled(o));
    if (_active < 0) {
      _active = last
          ? _visible.lastIndexWhere((o) => !isOptionDisabled(o))
          : _visible.indexWhere((o) => !isOptionDisabled(o));
    }
  }

  /// Input 的外部模型同步也会回调 onChanged；防止选项回写文字被误当作查询并重开面板。
  void _setText(String text) {
    _syncingText = true;
    try {
      queryModel.value = text;
    } finally {
      _syncingText = false;
    }
  }

  /// 值分组可能在自己的 Builder 中同步外部模型，浮层刷新延到帧末，避免祖先构建期更新。
  void _queuePanel() {
    if (_panelQueued) return;
    _panelQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _panelQueued = false;
      if (mounted) _revision.value++;
    });
  }

  /// Popup 缓存一次打开的内容；独立通知浮层，不依赖触发器重建间接刷新搜索结果。
  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _revision.value++;
  }

  /// 打开时保留输入焦点；空候选仍可显示空态。禁用/只读时无操作。
  void open() {
    if (!mounted || !enabled || _open) return;
    triggerFocusNode.requestFocus();
    _query = '';
    _filter();
    _resetActive();
    _popup.currentState?.open();
  }

  /// 关闭候选面板，放弃未提交的查询。
  void close() => _popup.currentState?.close();

  /// 切换面板的开闭状态。
  void toggle() => _open ? close() : open();

  void _opened(bool open) {
    if (!mounted) return;
    _open = open;
    _space = false;
    _typing?.cancel();
    _typeahead = '';
    if (!open) _setText(displayText);
    _refresh();
    if (open) _reveal();
    widget.onOpenChanged?.call(open);
  }

  /// 用户查询不提交业务值；组字在 Input 确认后才会通知这里。
  void setQuery(String text) {
    if (!mounted || !enabled || _syncingText) return;
    if (!_open) open();
    _query = text;
    _setText(text);
    _filter();
    _refresh();
    _reveal();
    widget.onQueryChanged?.call(text);
  }

  /// 单选显式写值，允许自定义输入场景写入尚不在候选中的业务值。
  void setValue(T? next) {
    if (mounted && enabled && !widget.multiple) _write?.call(next);
  }

  /// 选择候选时重新检查当前快照，失效、禁用或退场中的旧行不能执行。
  void choose(T next) {
    if (!mounted || !_open) return;
    final current = _optionsByValue[next];
    if (current == null || isOptionDisabled(current)) return;
    if (widget.multiple) {
      _toggle?.call(next);
    } else {
      _write?.call(next);
    }
    triggerFocusNode.requestFocus();
    if (!widget.multiple) close();
    _refresh();
  }

  /// 提交正在定位的候选，不会自动选中禁用项。
  void chooseActive() {
    final active = activeOption;
    if (active != null) choose(active.value);
  }

  /// 清除不切换浮层；多选清空沿用 CheckboxGroup.clear，不受交互下限约束。
  void clear() {
    if (!mounted || !enabled) return;
    if (widget.multiple) {
      _clearMulti?.call();
    } else {
      _write?.call(null);
    }
    _query = '';
    _setText('');
    _filter();
    triggerFocusNode.requestFocus();
    _refresh();
  }

  double _extent(BuildContext context) =>
      math.max(widget.optionExtent, (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(24) + 24);
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open || !_scroll.hasClients || _active < 0) return;
      final position = _scroll.position;
      final extent = _extent(context);
      final top = _active * extent, bottom = (_active + 1) * extent;
      final target = top < position.pixels
          ? top
          : bottom > position.pixels + position.viewportDimension
          ? bottom - position.viewportDimension
          : position.pixels;
      _scroll.jumpTo(target.clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  /// 供默认与定制 Input 使用的前置按键入口；组字和修饰键不抢占候选导航。
  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (!enabled || !triggerFocusNode.hasFocus || searchInputKey.currentState?.isComposing == true) return .ignored;
    final key = event.logicalKey;
    if (event is KeyUpEvent) {
      if (key == LogicalKeyboardKey.space && _space) {
        _space = false;
        _open ? chooseActive() : open();
        return .handled;
      }
      return .ignored;
    }
    if (key == LogicalKeyboardKey.escape) {
      _space = false;
      if (_open) {
        close();
        return .handled;
      }
      return .ignored;
    }
    if (key == LogicalKeyboardKey.tab) {
      close();
      return .ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) {
      return .ignored;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp) {
      final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      if (!_open) {
        open();
        _resetActive(last: step < 0);
      } else {
        for (var n = 1; n <= _visible.length; n++) {
          final i = (_active + step * n) % _visible.length;
          if (!isOptionDisabled(_visible[i])) {
            _active = i;
            break;
          }
        }
      }
      _refresh();
      _reveal();
      return .handled;
    }
    if (_open && (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end)) {
      _active = key == LogicalKeyboardKey.home
          ? _visible.indexWhere((o) => !isOptionDisabled(o))
          : _visible.lastIndexWhere((o) => !isOptionDisabled(o));
      _refresh();
      _reveal();
      return .handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _open ? chooseActive() : open();
      return .handled;
    }
    if (!widget.searchable && key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) _space = true;
      return .handled;
    }
    if (!widget.searchable && event is KeyDownEvent && event.character?.isNotEmpty == true) {
      if (!_open) open();
      _typeahead += event.character!.toLowerCase();
      _typing?.cancel();
      _typing = Timer(const Duration(milliseconds: 800), () => _typeahead = '');
      final match = _visible.indexWhere((o) => !isOptionDisabled(o) && o.text.toLowerCase().startsWith(_typeahead));
      if (match >= 0) _active = match;
      _refresh();
      _reveal();
      return .handled;
    }
    return .ignored;
  }

  /// 无品牌默认触发器；品牌构建器可替换卡面，但应使用同一状态入口。
  Widget buildDefaultTrigger(BuildContext context) {
    final icons = ComponentProvider.of(context).icons;
    return Div(
      focusNode: widget.searchable ? null : triggerFocusNode,
      autofocus: !widget.searchable && widget.autofocus,
      disabled: widget.disabled,
      style: Style(width: '100%', minWidth: 120, minHeight: 40, padding: .symmetric(horizontal: 8)).merge(widget.style),
      event: widget.searchable ? null : Event(onTap: (_) => toggle(), onKeyDown: _key, onKeyUp: _key),
      child: Row(
        children: [
          Expanded(
            child: widget.searchable
                ? Input(
                    key: searchInputKey,
                    modelValue: queryModel,
                    focusNode: triggerFocusNode,
                    autofocus: widget.autofocus,
                    readOnly: widget.readOnly,
                    disabled: widget.disabled,
                    placeholder: widget.placeholder,
                    onPressed: (_) => open(),
                    onChanged: setQuery,
                    onKeyEvent: handleKey,
                    onSubmitted: (_) => chooseActive(),
                  )
                : ExcludeSemantics(child: Div(child: displayText.isEmpty ? widget.placeholder : displayText)),
          ),
          if (canClear)
            Div(
              key: const ValueKey('select-clear'),
              style: Style(width: 40, height: 40, alignment: .center),
              semantics: Semantics(button: true, label: widget.clearLabel, onTap: clear),
              event: Button.wrapEvent(
                event: Event(onTapDown: (e) => e.stopPropagation()),
                onTap: (e) {
                  e.stopPropagation();
                  clear();
                },
              ),
              child: icons?.close ?? widget.clearLabel,
            ),
          if (icons != null) ExcludeSemantics(child: Div(child: _open ? icons.collapse : icons.expand)),
        ],
      ),
    );
  }

  void _key(KeyEventDetails event) {
    if (handleKey(triggerFocusNode, event.originalEvent) == .handled) {
      event.preventDefault();
      event.stopPropagation();
    }
  }

  Widget _panel(BuildContext context) => ValueListenableBuilder(
    valueListenable: _revision,
    builder: (context, _, _) {
      final extent = _extent(context);
      final selected = values.toSet();
      final showLeading = widget.multiple || selected.isNotEmpty || _hasLeading;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = (widget.menuWidth ?? math.max(120.0, constraints.minWidth)).clamp(
            constraints.minWidth,
            constraints.maxWidth,
          );
          return SizedBox(
            width: width,
            child: ExcludeFocus(
              child: widget.buildPanel(
                context,
                Div(
                  semantics: Semantics(container: true, explicitChildNodes: true, role: .menu),
                  style: Style(height: math.min(widget.menuMaxHeight, math.max(1, _visible.length) * extent)),
                  child: _visible.isEmpty
                      ? Div(
                          style: Style(alignment: .center),
                          child: widget.emptyText,
                        )
                      : TouchActionScope(
                          scrollController: _scroll,
                          child: Scroll.sliver(
                            primary: false,
                            controller: _scroll,
                            slivers: [
                              SliverFixedExtentList.builder(
                                itemExtent: extent,
                                itemCount: _visible.length,
                                itemBuilder: (context, index) {
                                  final option = _visible[index];
                                  final state = SelectOptionState<T>(
                                    option: option,
                                    index: index,
                                    selected: selected.contains(option.value),
                                    active: index == _active,
                                    disabled: isOptionDisabled(option),
                                  );
                                  final row = Div(
                                    key: ValueKey(option.value),
                                    selected: state.selected,
                                    disabled: state.disabled,
                                    style: widget.buildOptionStyle(context, state),
                                    event: Event(
                                      config: EventConfig(delayTouchUp: Duration.zero),
                                      onTap: (_) => choose(option.value),
                                      onPointerHover: (_) {
                                        if (!state.disabled && _active != index) {
                                          _active = index;
                                          _refresh();
                                        }
                                      },
                                    ),
                                    semantics: Semantics(
                                      container: true,
                                      mergeDescendants: true,
                                      role: .menuItem,
                                      selected: state.selected,
                                      enabled: !state.disabled,
                                      label: option.text,
                                      onTap: state.disabled ? null : () => choose(option.value),
                                    ),
                                    child: ExcludeSemantics(
                                      child: Row(
                                        spacing: 12,
                                        children: [
                                          if (showLeading)
                                            Div(
                                              style: Style(width: 24, height: 24, iconSize: 24, alignment: .center),
                                              child:
                                                  option.leading ??
                                                  (state.selected ? widget.selectedMark(context) : null),
                                            ),
                                          Expanded(
                                            child: Div(
                                              style: Style(maxLines: 1, textOverflow: .ellipsis),
                                              child: option.label ?? option.value,
                                            ),
                                          ),
                                          if (option.trailing != null) Div(child: option.trailing),
                                        ],
                                      ),
                                    ),
                                  );
                                  return TouchAction(
                                    enabled: !state.disabled,
                                    child: widget.decorateOption(context, state, row),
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
    },
  );

  Widget _body(BuildContext context) {
    final item = FormItem.maybeOf(context);
    _error =
        item?.error ??
        (item?.prop == null ? null : Form.maybeOf(context, listen: true, prop: item!.prop)?.errorMessages[item.prop]);
    final next = values;
    // 候选可以晚于业务值加载。关闭时用最新标签回填；打开时保留用户的查询和输入法组字。
    if (!_open && widget.searchable && searchInputKey.currentState?.isComposing != true) {
      final text = displayText;
      if (queryModel.value != text) _setText(text);
    }
    if (!listEquals(next, _lastValues)) {
      _lastValues = next;
      if (!_open || activeOption == null || isOptionDisabled(activeOption!)) _resetActive();
      _queuePanel();
    }
    return KeepFocusScope(
      child: Builder(
        builder: (context) => TapRegion(
          groupId: this,
          onTapOutside: (_) => close(),
          child: Popup(
            key: _popup,
            triggers: const {},
            preventBack: true,
            placement: widget.placement ?? PopupPlacement.bottomLeading(context),
            matchMinWidth: true,
            viewportPadding: const EdgeInsets.all(8),
            dismissOn: const {},
            transition: widget.transition,
            onOpening: (_) => enabled,
            onOpenChanged: _opened,
            popupBuilder: (context, child) => TapRegion(
              groupId: this,
              child: TapRegion(groupId: KeepFocusScope.groupOf(context), child: child),
            ),
            builder: _panel,
            child: Div(
              semantics: Semantics(
                container: true,
                explicitChildNodes: true,
                // 当前 Flutter 的 comboBox 角色缺少框架校验实现；沿用标准下拉按钮的
                // expanded/value/label 标记，搜索正文仍保留原生 textField 语义。
                button: !widget.searchable,
                label: widget.semanticLabel ?? widget.placeholder,
                value: widget.searchable ? null : displayText,
                enabled: !widget.disabled,
                expanded: _open,
                onTap: enabled ? toggle : null,
              ),
              child: widget.buildTrigger(context, this),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.multiple
      ? CheckboxGroup<T>(
          value: widget.values,
          modelValue: widget.modelValues,
          onChanged: widget.onValuesChanged,
          min: widget.min,
          max: widget.max,
          child: Builder(
            builder: (context) {
              final scope = CheckboxGroup.of(context) as CheckboxGroupScope<T>;
              _read = () => scope.modelValue;
              _toggle = (v) => scope.modelValue = v;
              _clearMulti = scope.clear;
              _limited = (v) => scope.hasElement(v) ? scope.disabledRemove : scope.disabledAdd;
              return _body(context);
            },
          ),
        )
      : RadioGroup<T>(
          value: widget.value,
          modelValue: widget.modelValue,
          onChanged: widget.onChanged,
          child: Builder(
            builder: (context) {
              final scope = RadioGroup.of(context) as RadioGroupScope<T>;
              _read = () => scope.modelValue == null ? <T>[] : [scope.modelValue!];
              _write = (v) => scope.modelValue = v;
              _limited = null;
              return _body(context);
            },
          ),
        );

  @override
  void dispose() {
    _typing?.cancel();
    _attachedFocus.removeListener(_focusChanged);
    _ownFocus.dispose();
    _revision.dispose();
    _scroll.dispose();
    queryModel.dispose();
    super.dispose();
  }
}
