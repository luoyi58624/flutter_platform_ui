part of 'select.dart';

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
