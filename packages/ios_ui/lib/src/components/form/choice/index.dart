import 'package:core_widgets/base_widgets.dart' show Checkbox, CheckboxGroup, FormModelValueMixin, Radio, RadioGroup;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../../app/index.dart';

/// 单选和多选共用的选项。业务值不依赖显示文案。
@immutable
class CupertinoChoice<T extends Object> {
  /// 创建一个带可选说明和禁用状态的选项。
  const CupertinoChoice({required this.value, required this.label, this.subtitle, this.disabled = false});

  /// 选项值。
  final T value;

  /// 主标题和说明。
  final Object label;
  final Object? subtitle;

  /// 禁用这一个选项。
  final bool disabled;
}

/// 独立布尔复选项。半选态表示一部分子项已选，点击时总是先请求全选。
class CupertinoCheckbox extends ModelValue<bool> {
  /// 传 value 设置初始值，用 modelValue 双向绑定；也可交给 CupertinoFormRow 的 prop 管理。
  const CupertinoCheckbox({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.label,
    this.subtitle,
    this.semanticLabel,
    this.focusNode,
    this.style,
    this.disabled = false,
    this.indeterminate = false,
    this.activeColor,
  });

  /// 可点击的标题和副标题。
  final Object? label, subtitle;

  /// 不显示标题时给读屏服务的说明。
  final String? semanticLabel;

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 覆盖整项样式或选中标记的颜色。
  final Style? style;
  final Color? activeColor;

  /// 是否禁用。半选状态由调用方根据子项选择情况决定。
  final bool disabled, indeterminate;

  @override
  State<CupertinoCheckbox> createState() => _CheckboxState();
}

class _CheckboxState extends State<CupertinoCheckbox>
    with ModelValueMixin<CupertinoCheckbox, bool>, FormModelValueMixin<CupertinoCheckbox, bool> {
  @override
  bool get defaultValue => false;

  @override
  Widget build(BuildContext context) => Checkbox(
    grouped: true,
    value: value,
    onChanged: (next) {
      if (widget.indeterminate && next == value) {
        notifyChanged(next);
      } else {
        setValue(next);
      }
    },
    focusNode: widget.focusNode,
    indeterminate: widget.indeterminate,
    semanticLabel: widget.semanticLabel,
    disabled: widget.disabled,
    style: _ChoiceBody.styleOf(context).merge(widget.style),
    builder: (_, checked) =>
        _ChoiceBody(checked: checked, label: widget.label, subtitle: widget.subtitle, activeColor: widget.activeColor),
  );
}

/// 有数量限制的多选组。在上下限处只禁用会违反限制的操作。
class CupertinoCheckboxGroup<T extends Object> extends StatelessWidget {
  /// 选项的业务值应互不重复。组内的值由同一个 CheckboxGroup 维护。
  const CupertinoCheckboxGroup({
    super.key,
    required this.items,
    this.value,
    this.modelValue,
    this.onChanged,
    this.min,
    this.max,
    this.disabled = false,
    this.activeColor,
  }) : assert(value == null || modelValue == null);

  /// 候选项，按顺序纵向排列。
  final List<CupertinoChoice<T>> items;

  /// 初始值或外部模型。
  final List<T>? value;
  final ValueNotifier<List<T>>? modelValue;

  /// 接收新列表，不会原地修改传入的集合。
  final ValueChanged<List<T>>? onChanged;

  /// 最少与最多选择数。
  final int? min, max;

  /// 统一禁用和选中色。
  final bool disabled;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    assert(items.map((e) => e.value).toSet().length == items.length, '选项的值不能重复');
    return CheckboxGroup<T>(
      value: value,
      modelValue: modelValue,
      min: min,
      max: max,
      onChanged: onChanged,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          for (final item in items)
            Builder(
              key: ValueKey(item.value),
              builder: (context) {
                final group = CheckboxGroup.of(context, option: item.value);
                return Checkbox(
                  grouped: true,
                  value: group.hasElement(item.value),
                  disabled: disabled || item.disabled || group.isLimited(item.value),
                  onChanged: (_) => group.toggleElement(item.value),
                  style: _ChoiceBody.styleOf(context),
                  builder: (_, checked) => _ChoiceBody(
                    checked: checked,
                    label: item.label,
                    subtitle: item.subtitle,
                    activeColor: activeColor,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// 单个单选项。可放在 RadioGroup 里，或通过 groupValue 和 onChanged 受控使用。
class CupertinoRadio<T extends Object> extends StatelessWidget {
  /// 值与当前选中项相等时显示圆点。独立使用且没有回调时只读。
  const CupertinoRadio({
    super.key,
    required this.value,
    this.groupValue,
    this.onChanged,
    this.label,
    this.subtitle,
    this.disabled = false,
    this.toggleable = false,
    this.focusNode,
    this.style,
    this.activeColor,
  });

  /// 该选项代表的值和独立使用时的组值。
  final T value;
  final T? groupValue;

  /// 用户选择时触发。允许取消选择时可收到 null。
  final ValueChanged<T?>? onChanged;

  /// 标题和副标题。
  final Object? label, subtitle;

  /// 禁用或允许再次点击清空。组内的清空策略由组决定。
  final bool disabled, toggleable;

  /// 外部焦点和样式。
  final FocusNode? focusNode;
  final Style? style;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf(context, option: value);
    final current = group == null ? groupValue : group.modelValue;
    final clear = group == null ? toggleable : !group.widget.required;
    return Radio(
      grouped: true,
      value: current == value,
      disabled: disabled || group == null && onChanged == null,
      focusNode: focusNode,
      toggleable: clear,
      style: _ChoiceBody.styleOf(context).merge(style),
      onChanged: (_) {
        final selected = (group == null ? groupValue : group.modelValue) == value;
        if (selected && !clear) return;
        if (group != null) group.modelValue = value;
        onChanged?.call(selected ? null : value);
      },
      builder: (context) => _ChoiceBody(
        checked: Div.of(context).isSelected,
        radio: true,
        label: label,
        subtitle: subtitle,
        activeColor: activeColor,
      ),
    );
  }
}

/// 共用业务值和方向键焦点策略的单选组。可选中一个值，也可显式允许清空。
class CupertinoRadioGroup<T extends Object> extends StatelessWidget {
  /// 默认不允许再次点击选中项来取消选择。
  const CupertinoRadioGroup({
    super.key,
    required this.items,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.allowEmpty = false,
    this.activeColor,
  }) : assert(value == null || modelValue == null);

  /// 不重复的选项。
  final List<CupertinoChoice<T>> items;

  /// 初始值或可空的外部模型。
  final T? value;
  final ValueNotifier<T?>? modelValue;

  /// 选择或清空时通知。
  final ValueChanged<T?>? onChanged;

  /// 是否禁用整组，以及是否允许清空。
  final bool disabled, allowEmpty;

  /// 选中标记颜色。
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    assert(items.map((e) => e.value).toSet().length == items.length, '选项的值不能重复');
    return RadioGroup<T>(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      required: !allowEmpty,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          for (final item in items)
            CupertinoRadio<T>(
              key: ValueKey(item.value),
              value: item.value,
              label: item.label,
              subtitle: item.subtitle,
              activeColor: activeColor,
              disabled: disabled || item.disabled,
            ),
        ],
      ),
    );
  }
}

/// 外层 Div 承担焦点、键盘与单次点击，动画只更新标记，不复制语义动作。
class _ChoiceBody extends StatelessWidget {
  const _ChoiceBody({required this.checked, this.label, this.subtitle, this.activeColor, this.radio = false});
  final bool? checked;
  final Object? label, subtitle;
  final Color? activeColor;
  final bool radio;

  static Style styleOf(BuildContext context) => .new(
    minWidth: 44,
    minHeight: 44,
    padding: const .symmetric(horizontal: 10, vertical: 6),
    direction: Directionality.of(context),
    cursor: SystemMouseCursors.click,
    userSelect: .none,
    fontSize: 17,
    borderRadius: .circular(12),
    onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2)),
    onTap: const .new(opacity: .65),
    onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
  );

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final modern = CupertinoComponents.of(context).version == .ios26;
    final ink = vars.textColor;
    final contrast = MediaQuery.highContrastOf(context);
    final marker = TweenAnimationBuilder<double>(
      duration: MediaQuery.disableAnimationsOf(context) ? .zero : const .new(milliseconds: 150),
      curve: Curves.easeOutCubic,
      tween: Tween(end: checked == false ? 0 : 1),
      builder: (context, t, _) => CustomPaint(
        size: const .square(23),
        painter: _Mark(
          t,
          radio,
          checked == null,
          modern,
          activeColor ?? vars.primary,
          ink.withValues(alpha: contrast ? .85 : .31),
        ),
      ),
    );
    if (label == null && subtitle == null) return marker;
    return Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        marker,
        Flexible(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              if (label != null) Div(child: label),
              if (subtitle != null)
                Div(
                  style: .new(fontSize: 13, color: ink.withValues(alpha: .6)),
                  child: subtitle,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Mark extends CustomPainter {
  const _Mark(this.t, this.radio, this.mixed, this.modern, this.color, this.edge);
  final double t;
  final bool radio, mixed, modern;
  final Color color, edge;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final outline = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(.9),
      .circular(
        radio
            ? r
            : modern
            ? 8
            : 5,
      ),
    );
    final ink = Paint()..isAntiAlias = true;
    if (t < 1) {
      ink
        ..style = .stroke
        ..strokeWidth = 1.7
        ..color = edge.withValues(alpha: edge.a * (1 - t));
      canvas.drawRRect(outline, ink);
    }
    if (t <= 0) return;
    ink
      ..style = .fill
      ..color = color.withValues(alpha: color.a * t);
    canvas.drawRRect(outline.inflate(.75), ink);
    ink.color = .fromRGBO(255, 255, 255, t);
    if (radio) {
      canvas.drawCircle(.new(r, r), r * .44 * t, ink);
    } else {
      ink
        ..style = .stroke
        ..strokeWidth = 2.45
        ..strokeCap = .round
        ..strokeJoin = .round;
      final path = mixed
          ? (Path()
              ..moveTo(6, r)
              ..lineTo(17, r))
          : (Path()
              ..moveTo(5.8, 11.8)
              ..lineTo(10, 16)
              ..lineTo(17.5, 7));
      final measure = path.computeMetrics().first;
      canvas.drawPath(measure.extractPath(0, t * measure.length), ink);
    }
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) =>
      t != oldDelegate.t ||
      mixed != oldDelegate.mixed ||
      radio != oldDelegate.radio ||
      color != oldDelegate.color ||
      edge != oldDelegate.edge ||
      modern != oldDelegate.modern;
}
