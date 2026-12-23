part of 'input.dart';

const _modelValueTypeMessage = '数字输入框的 modelValue 必须使用 ValueNotifier<num?>';

/// 单行数字输入框，使用 `num?` 交换数值，清空时为 null。
///
/// 编辑时保留「-」「1.」等草稿，失焦或步进时才按 [stepStrictly]、[precision]、[min]、[max] 规整。
/// 双向绑定请使用 `ValueNotifier<num?>`，确保能接收整数、小数和 null。
class const InputNumber({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,
  super.focusNode,
  super.readOnly,
  super.autofocus,
  super.tapRegionGroupId,
  super.disabled,
  super.onTapDown,
  super.onPressed,
  super.onDoubleTap,
  super.onLongPress,
  super.onFocus,
  super.onBlur,
  super.onKeyEvent,
  super.onAction,
  super.placeholder,
  super.inputConfiguration,
  super.viewStyle,
  super.style,
  super.placeholderStyle,
  super.caretStyle,
  super.error,
  super.scrollController,

  /// 是否显示两侧的步进按钮。关闭时仍可使用键盘上下键。
  final bool controls = true,

  /// 紧随数值的只读单位。编辑、复制与输入法仍使用原始数值草稿。
  final String? unit,

  /// 每次增减的步长。
  final num step = 1,

  /// 失焦或步进时取最接近的 [step] 整数倍。
  final bool stepStrictly = false,

  /// 允许的最小值。
  final num? min,

  /// 允许的最大值。
  final num? max,

  /// 小数位数，范围为 0 到 20。用于显示格式化与数值规整。
  final int? precision,
}) extends _InputBase<num?> {
  this
    : assert(
        modelValue is! ValueNotifier<num> &&
            modelValue is! ValueNotifier<int?> &&
            modelValue is! ValueNotifier<double?>,
        _modelValueTypeMessage,
      ),
      assert(step > 0 && step < double.infinity, 'step 必须是大于 0 的有限数'),
      assert(min == null || max == null || min <= max, 'min 不得大于 max'),
      assert(precision == null || (precision >= 0 && precision <= 20), 'precision 必须在 0 到 20 之间'),
      super(maxLine: 1);

  @override
  InputNumberState createState() => InputNumberState();
}

/// [InputNumber] 的编辑状态，负责文本与 `num?` 之间的转换和失焦规整。
class InputNumberState extends _InputBaseState<InputNumber, num?> {
  @override
  String? get trailingText {
    final unit = widget.unit?.trim();
    return unit == null || unit.isEmpty ? null : ' $unit';
  }

  /// 调用方没指定输入法配置时使用带符号、带小数点的数字键盘。
  @override
  TextInputConfiguration get defaultInputConfiguration => const TextInputConfiguration(
    inputType: TextInputType.numberWithOptions(signed: true, decimal: true),
    inputAction: TextInputAction.done,
  );

  @override
  void didUpdateWidget(covariant InputNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 改变显示精度时保留正在编辑的草稿，失焦仍按新的精度提交。
    if (widget.precision != oldWidget.precision && !focused && !isComposing) _syncContent();
  }

  @override
  num? coerceFormValue(Object? raw) => switch (raw) {
    final num value when value.isFinite => value,
    final String value => _parse(value),
    _ => null,
  };

  @override
  String _toContent(num? value) => value == null ? '' : _format(value);

  // 仅在失焦提交操作内规整，普通输入与未聚焦的程序编辑仍保留原始数值。
  bool _settlingOnBlur = false;

  /// 清空时写回 null；「-」等暂时无法解析的草稿沿用已提交的值。
  @override
  num? _toValue(String content) {
    final parsed = _parse(content);
    if (parsed == null) return content.trim().isEmpty ? null : value;
    return _settlingOnBlur ? _settle(parsed) : parsed;
  }

  @override
  void setValue(num? next) {
    final model = widget.modelValue;
    // ValueNotifier 协变，写回前检查窄类型，避免局部状态先更新。
    if (model is ValueNotifier<num> || model is ValueNotifier<int?> || model is ValueNotifier<double?>) {
      throw ArgumentError.value(model.runtimeType, 'InputNumber.modelValue', _modelValueTypeMessage);
    }
    super.setValue(next);
  }

  @override
  EditableInputRules get inputRules => (maxLength: null, inputFormatters: _formatters);

  // 只接受可能写成数字的文本：可选负号、数字、至多一个小数点；「-」「.」「1.」等中间态放行，
  // 其余编辑（字母、第二个小数点、中间的负号）整体拒绝，保持原文。
  static final _numberPattern = RegExp(r'^-?\d*\.?\d*$');
  static final List<TextInputFormatter> _formatters = [
    TextInputFormatter.withFunction((old, next) => _numberPattern.hasMatch(next.text) ? next : old),
  ];

  @override
  void finishEditingOnBlur() {
    _settlingOnBlur = true;
    try {
      // 先让输入规则确认或拒绝候选，绑定转换在本次提交内直接给出规整值。
      super.finishEditingOnBlur();
      final parsed = _parse(text);
      if (parsed != null) {
        final settled = _settle(parsed);
        if (settled != value) setValue(settled);
      }
      _syncContent();
    } finally {
      _settlingOnBlur = false;
    }
  }

  /// 是否仍能按步长减少数值。
  bool get canDecrease => _stepValue(-1) != null;

  /// 是否仍能按步长增加数值。
  bool get canIncrease => _stepValue(1) != null;

  /// 按 step 减少，按用户操作报告。
  void decrease() => stepBy(-1);

  /// 按 step 增加，按用户操作报告。
  void increase() => stepBy(1);

  /// 按指定档数步进。附属控件可同时聚焦并选中数值，便于继续输入。
  void stepBy(int steps, {bool selectText = false}) {
    if (disabled || readOnly || steps == 0) return;
    if (selectText) requestEditorFocus();
    final next = _stepValue(steps);
    if (next != null) setValue(next);
    // 数值已在边界时也可结束「1.」之类的中间态。
    _syncContent();
    if (selectText) selectAll();
  }

  num? _stepValue(int steps) {
    if (disabled || readOnly || steps == 0) return null;
    final current = value;
    final base = current ?? widget.min ?? 0;
    final sum = base + steps * widget.step;
    if (!sum.isFinite) return null;
    final digits = math.max(_decimals(base), _decimals(widget.step));
    final next = _settle(_round(sum, digits));
    if (!next.isFinite || current != null && (steps > 0 ? next <= current : next >= current)) return null;
    return next;
  }

  /// 按 step、precision、min/max 收敛数值；只在失焦和外部调用步进时执行。
  num _settle(num next) {
    final step = widget.step;
    final precision = _precision;
    if (widget.stepStrictly) next = _nearestStep(next, step);
    if (precision != null) next = num.parse(next.toStringAsFixed(precision));
    if (widget.min != null && next < widget.min!) next = widget.min!;
    if (widget.max != null && next > widget.max!) next = widget.max!;
    return next;
  }

  // `num.tryParse` 会把「NaN」「Infinity」解析成功；这类值无法比较也无法钳制，按无法解析处理。
  static num? _parse(String text) {
    final parsed = num.tryParse(text.trim());
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  // 比较十进制中点，避免 0.15 / 0.1 得到 1.499999… 后向下取整。
  static num _nearestStep(num value, num step) {
    final ticks = (value / step).abs();
    // 从 2^52 起 double 无法表示两个相邻整数的中点。
    if (ticks >= 0x10000000000000) return value;
    final lower = ticks.floor();
    final digits = _decimals(step);
    final middle = _round((lower + 0.5) * step, digits + 1);
    final count = value.abs() < middle ? lower : lower + 1;
    final snapped = value.sign * count * step;
    return _round(snapped.isFinite ? snapped : value.sign * lower * step, digits);
  }

  static int _decimals(num value) {
    if (value is int) return 0;
    final text = value.toString();
    final e = text.indexOf('e');
    final dot = text.indexOf('.');
    final end = e < 0 ? text.length : e;
    final fraction = dot < 0 ? 0 : end - dot - 1;
    final exponent = e < 0 ? 0 : int.parse(text.substring(e + 1));
    return math.max(0, fraction - exponent);
  }

  static num _round(num value, int digits) =>
      value is int || digits > 20 ? value : num.parse(value.toStringAsFixed(digits));

  // 规整格式时去掉整数值的「.0」。
  static final _trailingZero = RegExp(r'\.0$');

  int? get _precision {
    final precision = widget.precision;
    return precision == null ? null : RangeError.checkValueInInterval(precision, 0, 20, 'InputNumber.precision');
  }

  String _format(num value) {
    final precision = _precision;
    if (precision != null) return value.toStringAsFixed(precision);
    return value.toString().replaceFirst(_trailingZero, '');
  }

  /// 自定义按键优先。组字选词和带修饰键的选区操作不触发步进。
  @override
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    final result = super.onKeyEvent(node, event);
    if (result != KeyEventResult.ignored || event is KeyUpEvent || !focused || isComposing) return result;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed || keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        increase();
      case LogicalKeyboardKey.arrowDown:
        decrease();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Style _defaultStyle(BuildContext context) => super
      ._defaultStyle(context)
      .merge(
        Style(
          width: 168,
          textAlign: .center,
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: ComponentProvider.of(context).isDesktop ? 7 : 11),
        ),
      );

  @override
  Widget buildContent(BuildContext context, Widget editable) => Row(
    children: [
      if (widget.controls) _stepButton(context, increase: false),
      Expanded(child: editable),
      if (widget.controls) _stepButton(context, increase: true),
    ],
  );

  /// 按钮位于编辑根的 TapRegion 内，不抢占正文焦点或改变选区。
  Widget _stepButton(BuildContext context, {required bool increase}) {
    final enabled = increase ? canIncrease : canDecrease;
    final size = ComponentProvider.of(context).isDesktop ? 34.0 : 42.0;
    final color = Div.of(context).primary;
    return Button(
      disabled: !enabled,
      semanticLabel: increase ? '增加' : '减少',
      event: Event(
        onPointerDown: (event) {
          event.stopPropagation();
          event.preserveFocus();
        },
      ),
      onTap: (event) {
        event.stopPropagation();
        if (!event.defaultPrevented) stepBy(increase ? 1 : -1);
      },
      style: Style(
        width: size,
        height: size,
        fontSize: 20,
        lineHeight: 1,
        color: color,
        userSelect: .none,
        cursor: SystemMouseCursors.click,
        onHover: Style(bgColor: color.withValues(alpha: .08)),
        onFocusVisible: Style(bgColor: color.withValues(alpha: .12)),
        onTap: Style(bgColor: color.withValues(alpha: .16)),
        onDisabled: Style(opacity: disabled ? 1 : .4, cursor: SystemMouseCursors.forbidden),
      ),
      child: increase ? '+' : '−',
    );
  }
}
