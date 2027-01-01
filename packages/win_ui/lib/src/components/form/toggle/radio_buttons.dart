part of 'index.dart';

/// 互斥单选组。Tab 只停一次；方向键按实际阅读顺序循环选择，跳过禁用项。
///
/// [options] 中的值必须唯一，更新内容或顺序时请传入新列表。可传入初始 [value]，
/// 也可以用 [modelValue] 双向同步；[required] 为 false 时再次激活同项会清空选择。
/// [maxColumns] 是上限，窗口变窄或放大字号时会自动减少列数。
class const WinRadioButtons<T extends Object>({
  super.key,
  required super.options,
  super.value,
  super.modelValue,
  super.onChanged,
  super.disabled,
  final bool required = true,
  final int maxColumns = 1,
  final double minColumnWidth = 120,
}) extends _OptionGroup<T> {
  this : assert(maxColumns > 0), assert(minColumnWidth > 0 && minColumnWidth < double.infinity);
}

/// 横向选择栏。强调色下划线标出当前筛选条件，不创建页面或替调用方管理内容。
///
/// 可用 [SelectOption.leading] 放图标、[SelectOption.trailing] 放计数。
/// 宽度不足时显示滚动按钮，并在模型改选时只平移本栏，不移动外层窗口。
class const WinSelectorBar<T extends Object>({
  super.key,
  required super.options,
  super.value,
  super.modelValue,
  super.onChanged,
  super.disabled,
}) extends _OptionGroup<T>;

/// 值和表单由 RadioGroup 管理。两个入口只决定同一批选项的排列，不再转发一层 Widget。
sealed class const _OptionGroup<T extends Object>({
  super.key,
  required final List<SelectOption<T>> options,
  super.value,
  super.modelValue,
  super.onChanged,
  final bool disabled = false,
}) extends ModelValue<T?> {
  WinRadioButtons<T>? get _grid => this is WinRadioButtons<T> ? this as WinRadioButtons<T> : null;

  @override
  State<_OptionGroup<T>> createState() => _OptionGroupState<T>();
}

class _OptionGroupState<T extends Object> extends State<_OptionGroup<T>> {
  Widget? _body;
  final _strip = GlobalKey<ScrollState>();
  BuildContext? _current;
  bool _pending = false;

  /// 溢出按钮显示后会第二次压缩视口。按真实尺寸重新定位，避免尾项藏在翻页按钮下。
  /// 每帧合并一次，用户拖动或滚轮平移不改变尺寸，不会被拉回选中项。
  void _scheduleReveal() {
    if (_pending || _current == null) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      final item = _current;
      if (!mounted || item == null || !item.mounted) return;
      final position = _strip.currentState;
      final object = item.findRenderObject();
      if (object == null || !object.attached || position == null || !position.hasDimensions) return;
      if (position.maxScrollExtent > 0) position.ensureVisible(item, alignment: .5);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _body = null;
  }

  @override
  void didUpdateWidget(_OptionGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 保留相同选项的 Widget；外部改值仅重建 RadioGroup 订阅的前后两项。
    if (widget.options != oldWidget.options ||
        widget.disabled != oldWidget.disabled ||
        widget._grid?.maxColumns != oldWidget._grid?.maxColumns ||
        widget._grid?.minColumnWidth != oldWidget._grid?.minColumnWidth) {
      _body = null;
    }
  }

  Widget _layout() {
    _current = null;
    final grid = widget._grid;
    final max = grid?.maxColumns;
    final style = grid == null
        ? _barStyle(ControlSkin.of(context))
        : Style(alignment: Directionality.of(context) == .rtl ? .centerRight : .centerLeft);
    final items = [
      for (final option in widget.options)
        Radio<T>(
          key: max == null || max == 1 ? ValueKey(option.value) : null,
          value: option.value,
          label: grid == null ? null : _caption(option),
          disabled: widget.disabled || option.disabled,
          style: style,
          builder: grid != null
              ? null
              : (context) {
                  if (Div.of(context).isSelected) {
                    _current = context;
                    _scheduleReveal();
                  } else if (_current == context) {
                    _current = null;
                  }
                  return Div(child: _caption(option));
                },
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    if (max == null) {
      return WinScrollStrip(
        label: '选择栏',
        scrollKey: _strip,
        keepOffset: false,
        onDimensions: _scheduleReveal,
        child: Row(mainAxisSize: .min, children: items),
      );
    }
    if (max == 1) return Column(mainAxisSize: .min, crossAxisAlignment: .start, children: items);
    return LayoutBuilder(
      builder: (context, box) {
        final min = MediaQuery.textScalerOf(context).scale(14) / 14 * grid!.minColumnWidth;
        final capacity = box.hasBoundedWidth ? (box.maxWidth / min).floor() : max;
        final columns = capacity.clamp(1, max).clamp(1, items.length);
        final width = box.hasBoundedWidth ? box.maxWidth / columns : min;
        return Wrap(
          children: [
            for (var i = 0; i < items.length; i++)
              SizedBox(key: ValueKey(widget.options[i].value), width: width, child: items[i]),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    value: widget.value,
    modelValue: widget.modelValue,
    onChanged: widget.onChanged,
    required: widget._grid?.required ?? true,
    child: _body ??= _layout(),
  );

  Object _caption(SelectOption<T> item) {
    final label = item.label ?? item.text;
    if (item.leading == null && item.trailing == null) return label;
    return Row(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        if (item.leading case final prefix?) Div(child: prefix),
        Flexible(child: Div(child: label)),
        if (item.trailing case final suffix?) Div(child: suffix),
      ],
    );
  }

  Style _barStyle(ControlSkin s) => .new(
    minHeight: s.fluent ? 40 : 32,
    padding: const .symmetric(horizontal: 12, vertical: 6),
    widthFactor: 1,
    heightFactor: 1,
    alignment: .center,
    fontSize: s.fluent ? 14 : 13,
    lineHeight: 1.3,
    userSelect: .none,
    cursor: SystemMouseCursors.basic,
    color: s.controlInk,
    iconColor: s.controlInk,
    border: const .only(borderBottom: .new(borderWidth: 3, borderColor: .new(0x00000000))),
    onHover: .new(bgColor: s.hotFill),
    onTap: .new(bgColor: s.downFill),
    onSelected: .new(
      color: s.link,
      iconColor: s.link,
      border: .only(borderBottom: .new(borderWidth: 3, borderColor: s.stroke)),
    ),
    onDisabled: .new(color: s.disabledInk, iconColor: s.disabledInk),
    onFocusVisible: s.innerFocus,
  );
}
