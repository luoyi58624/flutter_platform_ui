part of 'toggle.dart';

/// 互斥单选组。Tab 只停一次；方向键按实际阅读顺序循环选择，跳过禁用项。
///
/// [options] 中的值必须唯一，更新内容或顺序时请传入新列表。可传入初始 [value]，
/// 也可以用 [modelValue] 双向同步；[required] 为 false 时再次激活同项会清空选择。
/// [maxColumns] 是上限，窗口变窄或放大字号时会自动减少列数。
class const WinRadioButtons<T extends Object>({
  super.key,
  required final List<SelectOption<T>> options,
  final T? value,
  final ValueNotifier<T?>? modelValue,
  final ValueChanged<T?>? onChanged,
  final bool required = true,
  final bool disabled = false,
  final int maxColumns = 1,
  final double minColumnWidth = 120,
}) extends StatelessWidget {
  this
    : assert(value == null || modelValue == null),
      assert(maxColumns > 0),
      assert(minColumnWidth > 0 && minColumnWidth < double.infinity);

  @override
  Widget build(BuildContext context) => _OptionGroup<T>(
    options: options,
    value: value,
    modelValue: modelValue,
    onChanged: onChanged,
    required: required,
    disabled: disabled,
    columns: maxColumns,
    columnWidth: minColumnWidth,
  );
}

/// 横向选择栏。强调色下划线标出当前筛选条件，不创建页面或替调用方管理内容。
///
/// 可用 [SelectOption.leading] 放图标、[SelectOption.trailing] 放计数。
/// 宽度不足时显示滚动按钮，并在模型改选时只平移本栏，不移动外层窗口。
class const WinSelectorBar<T extends Object>({
  super.key,
  required final List<SelectOption<T>> options,
  final T? value,
  final ValueNotifier<T?>? modelValue,
  final ValueChanged<T?>? onChanged,
  final bool disabled = false,
}) extends StatelessWidget {
  this : assert(value == null || modelValue == null);

  @override
  Widget build(BuildContext context) => _OptionGroup<T>(
    options: options,
    value: value,
    modelValue: modelValue,
    onChanged: onChanged,
    required: true,
    disabled: disabled,
  );
}

/// 只在选项、排版或禁用配置变化时重建列表。普通值回传走 RadioGroup 的逐值订阅，
/// 因而只通知之前和之后的两项，不重排整个工具栏。
class const _OptionGroup<T extends Object>({
  required final List<SelectOption<T>> options,
  required final T? value,
  required final ValueNotifier<T?>? modelValue,
  required final ValueChanged<T?>? onChanged,
  required final bool required,
  required final bool disabled,
  final int? columns,
  final double? columnWidth,
}) extends StatefulWidget {
  @override
  State<_OptionGroup<T>> createState() => _OptionGroupState<T>();
}

class _OptionGroupState<T extends Object> extends State<_OptionGroup<T>> {
  Widget? _body;
  ScrollDriver? _strip;
  BuildContext? _current;
  bool _pending = false;

  @override
  void dispose() {
    _strip?.dispose();
    super.dispose();
  }

  void _select(BuildContext item, bool selected) {
    if (!selected) {
      if (_current == item) _current = null;
      return;
    }
    _current = item;
    _scheduleReveal();
  }

  /// 溢出按钮显示后会第二次压缩视口。按真实尺寸重新定位，避免尾项藏在翻页按钮下。
  /// 每帧合并一次，用户拖动或滚轮平移不改变尺寸，不会被拉回选中项。
  void _scheduleReveal() {
    if (_pending || _current == null) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      final item = _current;
      if (!mounted || item == null || !item.mounted) return;
      final position = _strip?.positions.lastOrNull;
      final object = item.findRenderObject();
      if (object == null || !object.attached || position == null || !position.hasDimensions) return;
      if (position.maxScrollExtent > 0) position.ensureVisible(object, alignment: .5);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(_OptionGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.options != oldWidget.options ||
        widget.disabled != oldWidget.disabled ||
        widget.columns != oldWidget.columns ||
        widget.columnWidth != oldWidget.columnWidth) {
      _body = null;
      _current = null;
    }
  }

  Widget _layout() {
    final max = widget.columns;
    final items = [
      for (final option in widget.options)
        _Choice<T>(
          key: max == null || max == 1 ? ValueKey(option.value) : null,
          option: option,
          onSelection: max == null ? _select : null,
          disabled: widget.disabled || option.disabled,
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    if (max == null) {
      return WinScrollStrip(
        label: '选择栏',
        controller: _strip ??= ScrollDriver(
          keepOffset: false,
          onAttach: (p) => p.dimensions.addListener(_scheduleReveal),
          onDetach: (p) => p.dimensions.removeListener(_scheduleReveal),
        ),
        child: Row(mainAxisSize: .min, children: items),
      );
    }
    if (max == 1) return Column(mainAxisSize: .min, crossAxisAlignment: .start, children: items);
    return LayoutBuilder(
      builder: (context, box) {
        final min = MediaQuery.textScalerOf(context).scale(14) / 14 * widget.columnWidth!;
        final capacity = box.hasBoundedWidth ? (box.maxWidth / min).floor() : max;
        final columns = capacity.clamp(1, max).clamp(1, items.length);
        final width = box.hasBoundedWidth ? box.maxWidth / columns : min;
        return Wrap(
          children: [for (final item in items) SizedBox(key: ValueKey(item.option.value), width: width, child: item)],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    value: widget.value,
    modelValue: widget.modelValue,
    onChanged: widget.onChanged,
    required: widget.required,
    child: _body ??= _layout(),
  );
}

class const _Choice<T extends Object>({
  super.key,
  required final SelectOption<T> option,
  required final void Function(BuildContext, bool)? onSelection,
  required final bool disabled,
}) extends StatelessWidget {
  static final _bars = Expando<Style>();

  Object _caption() {
    final item = option;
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

  @override
  Widget build(BuildContext context) {
    final value = option.value;
    final group = RadioGroup.maybeOf(context, option: value)!;
    final selected = group.modelValue == value;
    final caption = _caption();
    final face = _Face(context, caption);
    final s = face.skin;
    final bar = onSelection != null;
    onSelection?.call(context, selected);
    return Radio(
      grouped: true,
      value: selected,
      disabled: disabled,
      onChanged: (_) => group.modelValue = value,
      style: !bar
          ? face.root.merge(.new(alignment: Directionality.of(context) == .rtl ? .centerRight : .centerLeft))
          : _bars[s] ??= .new(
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
            ),
      builder: bar
          ? (_) => Div(child: caption)
          : (context) => face.option(context, checked: Div.of(context).isSelected, radio: true),
    );
  }
}
