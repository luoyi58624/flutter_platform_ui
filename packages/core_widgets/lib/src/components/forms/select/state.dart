part of 'select.dart';

/// 选择器统一操作入口。自定义搜索器须把 searchInputKey、queryModel、triggerFocusNode
/// 和 handleKey 交给基础 Input，保证组字候选按键不触发选择。
class SelectState<T extends Object> extends State<Select<T>> {
  final _popup = GlobalKey<PopupState>();
  final _ownFocus = FocusNode(debugLabel: 'Select');
  final _revision = ValueNotifier(0);
  var _scroll = GlobalKey<ScrollState>();
  _SelectAnchor? _anchor;
  bool _alignSelection = false;

  /// 当前搜索编辑器，用于识别输入法组字；由自定义搜索触发器原样使用。
  final searchInputKey = GlobalKey<InputState>();

  /// 搜索文字模型，外部同步不会被当作用户查询再次打开面板。
  final queryModel = ValueNotifier('');
  late FocusNode _attachedFocus;
  RadioGroupScope<T>? _single;
  CheckboxGroupScope<T>? _multi;
  List<T>? _lastValues;
  late List<SelectOption<T>> _options;
  late Map<T, int> _indices;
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
  bool get canClear => enabled && widget.clearable && value != null;

  // 内部只读当前分组，不能把上一帧的快照用于同帧连续选择。仅对外或跨帧保存时复制。
  List<T> get _selection => _multi?.modelValue ?? [?_single?.modelValue];
  bool _isSelected(T item) => _multi?.hasElement(item) ?? _single?.modelValue == item;

  /// 按模型顺序返回当前选择的不可变快照。
  List<T> get values => List<T>.unmodifiable(_selection);

  /// 单选值，多选时为第一个值。
  T? get value => _multi?.modelValue.firstOrNull ?? _single?.modelValue;

  /// 当前单选项。外部值可能先于异步候选到达，此时返回 null。
  SelectOption<T>? get selectedOption => _optionFor(value);

  SelectOption<T>? _optionFor(T? value) {
    final index = _indices[value];
    return index == null ? null : _options[index];
  }

  /// 按候选顺序返回已选且仍在当前列表中的选项。
  List<SelectOption<T>> get selectedOptions => _options.where((o) => _isSelected(o.value)).toList(growable: false);

  /// 按业务值顺序显示选中项；尚未加载的候选临时使用业务值。
  String get displayText {
    String label(T v) => _optionFor(v)?.text ?? '$v';
    final multi = _multi;
    if (multi != null) return multi.modelValue.map(label).join(', ');
    final item = _single?.modelValue;
    return item == null ? '' : label(item);
  }

  /// 品牌触发器的静态摘要。不替代编辑器原文或读屏值。占位符在编辑器外测量时传入其实际文字样式。
  @protected
  String selectedCaption(BuildContext context, String text, double width, {Style? field}) {
    final selected = _lastValues;
    if (selected == null || selected.isEmpty || text.isEmpty || !width.isFinite || width <= 0) return text;
    final style = Div.of(context).textStyle;
    final em =
        MediaQuery.textScalerOf(context).scale(field?.fontSize ?? style.fontSize ?? 16) +
        (field?.letterSpacing ?? style.letterSpacing ?? 0);
    if (text.length * em <= width) return text;
    final direction = field?.direction ?? Directionality.of(context);
    final first = selected.first;
    final index = _indices[first];
    String fit(String label, double budget) {
      if (index == null || (_options[index].label ?? _options[index].value) != label) return label;
      final common = _OptionCaption._hiddenPrefix(_options, index, label, budget / em);
      return common == 0 ? label : _OptionCaption._fit(context, label, common, direction, budget, field: field);
    }

    if (selected.length == 1) return fit(text, width);
    // 按模型顺序取真实首项，标签内可能含逗号，绝不从拼接结果反推数量。
    final label = index == null ? '$first' : _options[index].text;
    return _OptionCaption._fit(
      context,
      text,
      0,
      direction,
      width,
      field: field,
      group: (first: label, total: selected.length, crop: (budget) => fit(label, budget)),
    );
  }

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
    if (_attachedFocus.hasFocus) {
      if (!_open) _selectLabel();
      return;
    }
    _space = false;
    // Focus 可以在布局阶段重新附着；关闭延后到帧末并复核，不能在子树构建中 setState。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _attachedFocus.hasFocus) return;
      if (_open) {
        close();
      } else if (widget.searchable) {
        // 点外部时 Popup 可能先于 Input 失焦而关闭，等组字自然结束后再还原业务标签。
        _setText(displayText);
      }
    });
  }

  /// 键盘移入或提交选项后，直接键入应替换标签，而不是向标签末尾追加查询。
  void _selectLabel() {
    if (!enabled || !widget.searchable || !triggerFocusNode.hasPrimaryFocus) return;
    final input = searchInputKey.currentState;
    if (input != null && !input.isComposing && input.text.isNotEmpty) input.selectAll();
  }

  @override
  void didUpdateWidget(Select<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (triggerFocusNode != _attachedFocus) {
      _attachedFocus.removeListener(_focusChanged);
      _attachedFocus = triggerFocusNode..addListener(_focusChanged);
    }
    final previous = _active;
    final changed = !identical(oldWidget.options, widget.options);
    if (changed) _indexOptions();
    // 查询变化时已同步过滤。自定义条件可能捕获可变状态，不能仅凭回调身份复用。
    if (changed || oldWidget.filter != null || widget.filter != null) _filter();
    if (!enabled) close();
    _queuePanel();
    // 等长异步换序可能没有尺寸变化。仅跟随确实换了下标的高亮，普通重建保留滚动位置。
    if (_open && _active != previous) _reveal();
  }

  /// 面板内行的禁用规则也供键盘与读屏使用，不只改变颜色。
  bool isOptionDisabled(SelectOption<T> option) =>
      !enabled || option.disabled || (_multi?.isLimited(option.value) ?? false);

  /// 只在候选快照更换时建索引，避免每个选中值和每个可见行重复扫描所有候选。
  void _indexOptions() {
    _options = List.unmodifiable(widget.options);
    _indices = {for (var i = 0; i < _options.length; i++) _options[i].value: i};
    assert(_indices.length == widget.options.length, 'SelectOption.value 必须唯一');
    _hasLeading = widget.options.any((option) => option.leading != null);
  }

  /// 过滤保留仍可用的候选高亮，不把过滤结果自动提交为选中值。
  void _filter({bool reset = false}) {
    final previous = reset ? null : activeOption?.value;
    final query = _query.toLowerCase();
    // 整表只在候选换代时复制一次，空查询时开合、清空或回填不再重新过滤并分配整张表。
    _visible = query.isEmpty
        ? _options
        : List.unmodifiable(
            _options.where((o) => widget.filter?.call(o, _query) ?? o.text.toLowerCase().contains(query)),
          );
    _active = previous == null ? -1 : _enabledIndex(previous);
    if (_active < 0) _resetActive();
  }

  /// 空查询复用候选索引。只有过滤后的子集需要按面板顺序重新查找。
  int _enabledIndex(T value) {
    if (!identical(_visible, _options)) {
      return _visible.indexWhere((o) => o.value == value && !isOptionDisabled(o));
    }
    final i = _indices[value];
    return i == null || isOptionDisabled(_options[i]) ? -1 : i;
  }

  void _resetActive({bool last = false}) {
    _active = -1;
    if (!enabled) return;
    final selected = _selection;
    if (selected.length > 1 && !identical(_visible, _options)) {
      _active = _visible.indexWhere((o) => _isSelected(o.value) && !isOptionDisabled(o));
    } else {
      // 多选保留原来的候选顺序，不以模型中最近一次勾选的顺序为准。
      for (final value in selected) {
        final i = _enabledIndex(value);
        if (i >= 0 && (_active < 0 || i < _active)) _active = i;
      }
    }
    if (_active < 0) {
      _active = last
          ? _visible.lastIndexWhere((o) => !isOptionDisabled(o))
          : _visible.indexWhere((o) => !isOptionDisabled(o));
    }
  }

  /// Input 的外部模型同步也会回调 onChanged；防止选项回写文字被误当作查询并重开面板。
  void _setText(String text) {
    if (queryModel.value == text || searchInputKey.currentState?.isComposing == true) return;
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
  void open() => _show('');

  /// 展示标签不属于编辑草稿。由输入触发打开时保留刚提交的整段文本，不能先写空串打断输入法。
  void _show(String query) {
    if (!mounted || !enabled || _open) return;
    triggerFocusNode.requestFocus();
    _query = query;
    if (widget.searchable) _setText(query);
    _filter(reset: true);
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
    if (open) {
      // Popup 退场中重开会复用面板。只更新本次列表身份，触发器和输入焦点保持不变。
      _scroll = .new();
      _alignSelection = true;
    } else {
      _scroll.currentState?.dimensions.removeListener(_dimensionsChanged);
      if (_query.isNotEmpty) {
        _query = '';
        _filter(reset: true);
      }
      _setText(displayText);
      _selectLabel();
    }
    _refresh();
    widget.onOpenChanged?.call(open);
  }

  /// 用户查询不提交业务值；组字在 Input 确认后才会通知这里。
  void setQuery(String text) {
    if (!mounted || !enabled || _syncingText) return;
    // Input 在失焦时会确认最后一段组字，不能把这次回写当作主动检索再抢回焦点。
    if (!triggerFocusNode.hasFocus && searchInputKey.currentState != null && queryModel.value == text) return;
    if (!_open) {
      _show(text);
    } else {
      _query = text;
      _setText(text);
      _filter();
      _refresh();
      _reveal();
    }
    widget.onQueryChanged?.call(text);
  }

  /// 单选显式写值，允许自定义输入场景写入尚不在候选中的业务值。
  void setValue(T? next) {
    if (mounted && enabled && !widget.multiple) _single?.modelValue = next;
  }

  /// 只有用户确认选项或主动清空才放弃组字。回到最后一次确认的查询，
  /// 让编辑器抵消临时候选，不把它写入搜索回调和撤销历史。
  void _cancelPreedit() {
    final input = searchInputKey.currentState;
    if (input != null && input.isComposing) input.replaceRange(0, input.text.length, queryModel.value);
  }

  /// 选择候选时重新检查当前快照，失效、禁用或退场中的旧行不能执行。
  void choose(T next) {
    if (!mounted || !_open) return;
    final current = _optionFor(next);
    if (current == null || isOptionDisabled(current)) return;
    _cancelPreedit();
    if (widget.multiple) {
      // T 本身也可能是 Iterable，不能把单个业务值当作整组赋值。
      _multi?.toggleElement(next);
      // 连续多选完成一次检索后恢复完整候选，保留编辑根、输入法和刚选中的定位。
      if (widget.searchable && _query.isNotEmpty && searchInputKey.currentState?.isComposing != true) {
        _query = '';
        _setText('');
        _filter();
        _reveal();
      }
    } else {
      _single?.modelValue = next;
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
    _cancelPreedit();
    if (widget.multiple) {
      _multi?.clear();
    } else {
      _single?.modelValue = null;
    }
    _query = '';
    _setText('');
    _filter();
    triggerFocusNode.requestFocus();
    _refresh();
  }

  double _extent(BuildContext context) {
    final extent = resolveOptionExtent(context);
    assert(extent.isFinite && extent > 0);
    return extent;
  }

  /// 首次挂载传入初值；字号或可用高度改变时，旧行程可能容不下新目标。
  /// 在子列表布局前登记行命令，让它用本轮行高、视口定位，首帧的绘制和命中保持一致。
  double _prepareWindow(double extent, double viewport, double max) {
    final position = _scroll.currentState;
    if (position == null || !position.hasDimensions) return _offsetFor(0, extent, viewport, 0, max);
    final pixels = position.offset;
    if (!_open ||
        viewport <= 0 ||
        position.isScrolling.value ||
        position.viewportDimension == viewport && position.maxScrollExtent == max) {
      return pixels;
    }
    final target = _offsetFor(pixels, extent, viewport, 0, max);
    if (target != pixels) {
      final index = _alignSelection ? _anchor?.index ?? _active : _active;
      final room = viewport - extent;
      final alignment = room == 0 ? 0.0 : (index * extent - target) / room;
      position.jumpToIndex(index, alignment: alignment);
    }
    return target;
  }

  /// 列表首次挂载或从空结果恢复时，订阅本层实际尺寸。只观察尺寸，普通滚动不追高亮。
  void _watchDimensions() {
    final key = _scroll;
    if (!_open || key.currentState != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open || key != _scroll) return;
      key.currentState?.dimensions.addListener(_dimensionsChanged);
    });
  }

  void _dimensionsChanged() {
    if (_scroll.currentState?.isScrolling.value == false) _revealActive();
  }

  /// 键盘和查询切换到高亮行定位；旧面板的帧尾任务不能移动重开后的列表。
  void _reveal() {
    _alignSelection = false;
    final key = _scroll;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (key == _scroll) _revealActive();
    });
  }

  void _revealActive() {
    final position = _scroll.currentState;
    if (!mounted || !_open || position == null || !position.hasDimensions) return;
    final offset = _offsetFor(
      position.offset,
      _anchor?.extent ?? _extent(context),
      position.viewportDimension,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (offset != position.offset) position.jumpTo(offset);
  }

  /// 原位打开对齐业务选中值（包括禁用项）；其他情况只移动显露高亮所需的最短距离。
  double _offsetFor(double pixels, double extent, double viewport, double min, double max) {
    if (viewport <= 0 || _visible.isEmpty) return pixels;
    if (_anchor case final anchor? when _alignSelection) return anchor.scrollOffset.clamp(min, max);
    if (_active < 0) return pixels;
    final top = _active * extent;
    final room = viewport - extent;
    // 视口比一项还矮时，上下边不可能同时可见。始终居中，避免后续尺寸通知
    // 把同一项反复吸到两端；空间恢复后仍只滚动刚好显露整行的距离。
    final target = room < 0 ? top - room / 2 : pixels.clamp(top - room, top);
    return target.clamp(min, max);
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
    if (Shortcut.escape.matches(event)) {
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

  /// 未显式配置的读屏文案、菜单尺寸和动效由当前设计提供。
  @protected
  String get clearLabel => widget.clearLabel ?? 'Clear';

  @protected
  Object get emptyText => widget.emptyText ?? 'No options';

  @protected
  double get menuMaxHeight => widget.menuMaxHeight ?? 320;

  @protected
  PopupTransition? get transition => widget.transition;

  /// 面板外壳不参与命令或焦点管理。
  @protected
  Widget buildPanel(BuildContext context, Widget child) =>
      Div(style: widget.panelStyle ?? _defaultPanelStyle, child: child);

  /// 非编辑单选框可返回 [buildPanel] 中列表外的留白，让当前选项在触发器原位展开。
  /// 默认返回 null，沿用方向定位。显式 [Select.placement]、没有匹配值、搜索和多选时不启用。
  @protected
  EdgeInsetsGeometry? selectedItemInsets(BuildContext context) => null;

  /// 计算一个候选实际占用的高度。品牌可调整行密度；虚拟列表和键盘定位共用该结果。
  /// 结果必须是有限正数，并能容纳当前字号的文字、图标及内边距。
  @protected
  double resolveOptionExtent(BuildContext context) => math.max(
    widget.optionExtent ?? 48,
    (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(24) + 24,
  );

  /// 行外观与行装饰独立于基础激活入口。
  @protected
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) =>
      widget.optionStyle ?? option._defaultStyle;

  /// 装饰已经包含选择、键盘和语义的行，不要再创建激活入口。
  @protected
  Widget decorateOption(BuildContext context, SelectOptionState<T> option, Div row) => row;

  /// 业务选中标记。只用背景色表示选中的品牌可返回 null；没有前缀时不再预留空列。
  @protected
  Object? selectedMark(BuildContext context) => widget.icons?.check ?? Components.instance.icons.check;

  /// 非搜索触发器只换外观，焦点、键盘和点击共用基础选择器的事件入口。
  /// 需要长按方向键连续导航时开启 [repeatKeys]，默认只处理按下与松开。
  Widget buildTriggerBox({required Style style, required Widget child, bool repeatKeys = false}) => Div(
    focusNode: widget.searchable ? null : triggerFocusNode,
    autofocus: !widget.searchable && widget.autofocus,
    disabled: widget.disabled,
    style: style,
    event: widget.searchable
        ? null
        : .new(
            onTap: (e) {
              if (!e.defaultPrevented) toggle();
            },
            onKeyDown: _key,
            onKeyRepeat: repeatKeys ? _key : null,
            onKeyUp: _key,
          ),
    child: child,
  );

  /// 默认触发器。平台只覆写外观，自定义触发器优先且共用焦点、搜索模型和按键。
  Widget buildDefaultTrigger(BuildContext context) {
    final icons = widget.icons;
    final style = widget.style ?? StyleContext(context).getStyle(Tokens.select);
    late final text = displayText;
    return buildTriggerBox(
      style: style ?? _defaultTriggerStyle,
      child: Row(
        children: [
          Expanded(
            child: widget.searchable
                ? Input(
                    key: searchInputKey,
                    // 外层已绘制字段，搜索只复用编辑行为。
                    style: style == null ? const .new(minHeight: 40) : const .new(),
                    modelValue: queryModel,
                    focusNode: triggerFocusNode,
                    autofocus: widget.autofocus,
                    readOnly: widget.readOnly,
                    disabled: widget.disabled,
                    placeholder: _open && value != null ? text : widget.placeholder,
                    onPressed: (_) => open(),
                    onChanged: setQuery,
                    onKeyEvent: handleKey,
                    onSubmitted: (_) => chooseActive(),
                  )
                : ExcludeSemantics(
                    child: Div(
                      style: style == null && text.isEmpty ? _defaultPlaceholderStyle : null,
                      child: text.isEmpty ? widget.placeholder : text,
                    ),
                  ),
          ),
          if (canClear)
            Div(
              key: const ValueKey('select-clear'),
              style: Style(width: 40, height: 40, alignment: .center),
              semantics: Semantics(button: true, label: clearLabel, onTap: clear),
              event: Button.wrapEvent(
                event: Event(onTapDown: (e) => e.stopPropagation()),
                onTap: (e) {
                  e.stopPropagation();
                  clear();
                },
              ),
              child: icons?.close ?? clearLabel,
            ),
          if (icons != null || style == null && !widget.searchable)
            ExcludeSemantics(
              child: Div(
                // 复用内联三角标记，不依赖图标字体或网络加载。
                style: icons == null ? _defaultArrowStyle : null,
                child: _open
                    ? icons?.collapse ?? Components.instance.icons.sortAscending
                    : icons?.expand ?? Components.instance.icons.sortDescending,
              ),
            ),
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

  Widget _body(BuildContext context) {
    _multi = widget.multiple ? CheckboxGroup.of(context) as CheckboxGroupScope<T> : null;
    _single = widget.multiple ? null : RadioGroup.of(context) as RadioGroupScope<T>;
    final item = FormItem.maybeOf(context);
    _error =
        item?.error ??
        (item?.prop == null ? null : Form.maybeOf(context, listen: true, prop: item!.prop)?.errorMessages[item.prop]);
    final next = _selection;
    // 候选可以晚于业务值加载。关闭时用最新标签回填；打开时保留用户的查询和输入法组字。
    if (!_open && widget.searchable && searchInputKey.currentState?.isComposing != true) {
      final text = displayText;
      if (queryModel.value != text) {
        _setText(text);
        _selectLabel();
      }
    }
    final changed = !listEquals(next, _lastValues);
    if (changed) {
      _lastValues = List<T>.unmodifiable(next);
      _queuePanel();
    }
    // 分组在 didUpdateWidget 之后才收到新的 min/max。复用候选时也要按最新限制复核高亮。
    final active = activeOption;
    if ((changed && !_open) || active == null || isOptionDisabled(active)) {
      final previous = _active;
      _resetActive();
      if (_open && _active != previous) _reveal();
    }
    final anchor = _anchor = _selectionAnchor(context, next.firstOrNull);
    return KeepFocusScope(
      child: Builder(
        // 编辑器把选区手柄和工具栏放在 Overlay 中。触发器和浮层都沿用同一保持焦点区域，
        // 否则拖动手柄会被当作外部点击，提前关闭并用已选标签覆盖查询。
        builder: (context) => TapRegion(
          groupId: KeepFocusScope.groupOf(context),
          onTapOutside: (_) => close(),
          child: Popup(
            key: _popup,
            triggers: const {},
            preventBack: true,
            placement: widget.placement ?? PopupPlacement.bottomLeading(context),
            heightLimitBuilder: anchor?.measure,
            positionBuilder: anchor?.position,
            matchMinWidth: widget.menuWidth == null,
            // 键盘压缩视口后，优先缩小可滚动列表，不能覆盖搜索正文或把清空操作误点成选项。
            anchorPolicy: const (hideWhenClipped: true, sideWidthFloor: null, minPanelHeight: 0.0),
            viewportPadding: anchor == null ? const .all(8) : .zero,
            dismissOn: const {},
            transition: transition,
            onOpening: (_) => enabled,
            onOpenChanged: _opened,
            popupBuilder: (context, child) => TapRegion(groupId: KeepFocusScope.groupOf(context), child: child),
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
              child: widget.triggerBuilder?.call(context, this) ?? buildDefaultTrigger(context),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = Builder(builder: _body);
    return widget.multiple
        ? CheckboxGroup<T>(
            value: widget.values,
            modelValue: widget.modelValues,
            onChanged: widget.onValuesChanged,
            min: widget.min,
            max: widget.max,
            child: child,
          )
        : RadioGroup<T>(value: widget.value, modelValue: widget.modelValue, onChanged: widget.onChanged, child: child);
  }

  @override
  void dispose() {
    _typing?.cancel();
    _scroll.currentState?.dimensions.removeListener(_dimensionsChanged);
    _attachedFocus.removeListener(_focusChanged);
    _ownFocus.dispose();
    _revision.dispose();
    queryModel.dispose();
    super.dispose();
  }
}
