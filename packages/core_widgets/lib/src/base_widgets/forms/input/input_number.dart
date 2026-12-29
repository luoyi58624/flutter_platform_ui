part of 'input.dart';

const _modelValueTypeMessage = '数字输入框的 modelValue 必须使用 ValueNotifier<num?>';

/// 无预设外观的单行数字输入框，使用 `num?` 交换数值，清空时为 null。
/// 可通过 [InputNumberState.stepBy] 在外部组合步进按钮。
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
  super.style,
  super.placeholderStyle,
  super.themeData,
  super.caretStyle,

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

  /// 小数位数，范围为 0 到 20。显示与提交按十进制舍入，中点远离零。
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
  Style? get fieldStyle => StyleContext(context).getStyle(Tokens.inputNumber, widget.style);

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
  String? get _draftError {
    final raw = text;
    if (raw.isEmpty || _numberPattern.hasMatch(raw) && _parse(raw) != null) return null;
    // 输入法候选尚未通过 formatter，不能把科学计数法等 num.tryParse 接受的文本当作合法编辑。
    final rules = formState?.widget.rules?[formProp];
    return rules?.whereType<RequiredFormRule>().firstOrNull?.message ?? '请输入有效数字';
  }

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
      _restoreNumber();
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
    _restoreNumber();
    if (selectText) selectAll();
  }

  /// 恢复原数不一定触发值变更（例如 Tab 离开单独的负号），也要撤掉残稿错误。
  void _restoreNumber() {
    final retry = formError != null && _draftError != null;
    _syncContent();
    if (retry) formState!.recheckError(formProp!);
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
    if (precision != null) next = _round(next, precision);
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

  static num _round(num value, int digits) => value is int || digits > 20 ? value : num.parse(_fixed(value, digits));

  /// 以 num 的最短十进制表示为准。直接 toStringAsFixed 会把 1.005 显示成 1.00，
  /// 精度较高时还会把 0.1 的二进制尾数当成用户输入。只有进位时才做大整数运算。
  static String _fixed(num value, int precision) {
    if (!value.isFinite) return value.toString();
    final raw = value.toString();
    final e = raw.indexOf('e');
    final exponent = e < 0 ? 0 : int.parse(raw.substring(e + 1));
    final mantissa = raw.substring(value.isNegative ? 1 : 0, e < 0 ? null : e);
    final dot = mantissa.indexOf('.');
    final digits = mantissa.replaceFirst('.', '');
    final cut = (dot < 0 ? digits.length : dot) + exponent + precision;
    var kept = cut <= 0 ? '0' : digits.padRight(cut, '0').substring(0, cut);
    if (cut >= 0 && cut < digits.length && digits.codeUnitAt(cut) >= 0x35) {
      kept = (BigInt.parse(kept) + BigInt.one).toString();
    }
    final sign = value.isNegative && kept.contains(_nonZero) ? '-' : '';
    if (precision == 0) return '$sign$kept';
    final padded = kept.padLeft(precision + 1, '0');
    final point = padded.length - precision;
    return '$sign${padded.substring(0, point)}.${padded.substring(point)}';
  }

  static final _nonZero = RegExp('[1-9]');

  // 规整格式时去掉整数值的「.0」。
  static final _trailingZero = RegExp(r'\.0$');

  int? get _precision {
    final precision = widget.precision;
    return precision == null ? null : RangeError.checkValueInInterval(precision, 0, 20, 'InputNumber.precision');
  }

  String _format(num value) {
    final precision = _precision;
    if (precision != null) return _fixed(value, precision);
    final raw = value.toString();
    // 科学计数法不符合输入规则，会令用户无法在现有小数后继续键入。
    if (raw.contains('e')) return _fixed(value, _decimals(value));
    return raw.replaceFirst(_trailingZero, '');
  }

  /// 自定义按键优先。组字选词和带修饰键的选区操作不触发步进。
  @override
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    final result = super.onKeyEvent(node, event);
    if (result != KeyEventResult.ignored || event is KeyUpEvent || !focused || isComposing || readOnly || disabled) {
      return result;
    }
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
}
