import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/base_widgets.dart'
    show DatePickerState, PickerField, PickerFieldState, PickerOption, PickerSession, Tokens, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../calendar/index.dart';
import '../color_picker/index.dart';
import '../picker/index.dart';

/// 确认式单选字段。只有点完成才把滚轮草稿写入模型；取消、下拉和外部改值不提交。
///
/// 候选全部禁用或为空时字段不可打开。已绑定的无效值仅回退显示，不触发写入。
class const IosPickerField<T extends Object>({
  super.key,

  /// 业务值不可重复，候选变化时请替换列表。
  required final List<PickerOption<T>> items,
  super.value,
  super.modelValue,
  super.onChanged,
  super.disabled,
  super.readOnly,
  super.autofocus,
  super.focusNode,
  super.placeholder = '请选择',
  super.semanticLabel,
  super.confirmText = '完成',
  super.cancelText = '取消',
  super.style,
}) extends PickerField<T> {
  @override
  T? resolve(T? requested) {
    final valid = items.where((item) => !item.disabled);
    return (valid.where((item) => item.value == requested).firstOrNull ?? valid.firstOrNull)?.value;
  }

  @override
  Object get pickerConfiguration => items;

  @override
  String format(T value) => items.where((item) => item.value == value).firstOrNull?.text ?? placeholder ?? '';

  @override
  PickerFieldState<T> createState() => _IosPickerFieldState<T>();
}

class _IosPickerFieldState<T extends Object> extends PickerFieldState<T> with IosPickerSheet<T> {
  @override
  Widget buildPanel(BuildContext context, PickerSession<T> session) => IosPicker<T>(
    items: (widget as IosPickerField<T>).items,
    value: session.value,
    onChanged: session.select,
    semanticLabel: widget.semanticLabel,
    style: .new(vars: {Tokens.picker: themeData}),
  );
}

/// 同一日期字段可在 iOS 主题中选择月历或滚轮。
class IosDatePickerState extends DatePickerState with IosPickerSheet<DateTime> {
  @override
  String get displayText =>
      value == null ? widget.placeholder ?? '选择日期' : themeData.formatDate?.call(resolved!) ?? super.displayText;

  @override
  Object get pickerConfiguration => (super.pickerConfiguration, openLarge, themeData.weekStart);

  @override
  bool get openLarge => themeData.calendar == true;

  @override
  Widget buildPanel(BuildContext context, PickerSession<DateTime> session) {
    final (:first, :last) = widget.bounds(session.initial);
    if (openLarge) {
      return IosCalendar(
        minimumDate: first,
        maximumDate: last,
        style: .new(vars: {Tokens.picker: themeData}),
        value: session.value,
        onChanged: session.select,
      );
    }
    return IosDatePicker(
      minimumDate: first,
      maximumDate: last,
      value: session.value,
      onChanged: session.select,
      style: .new(vars: {Tokens.picker: themeData}),
    );
  }
}

/// 颜色选择按钮。点击打开带临时草稿的 Sheet，只有点确认才更新模型或表单。
///
/// [value] 与 [modelValue] 二选一。未选颜色时用 [Style.iconColor] 预览，色环直径取 [Style.iconSize]。
class const IosColorWell({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,
  super.disabled,
  super.readOnly,
  super.autofocus,
  super.focusNode,
  super.semanticLabel = '选择颜色',
  super.placeholder = '未选择颜色',
  super.cancelText = '取消',
  super.confirmText = '完成',
  super.style,

  /// 关闭后隐藏不透明度，确认的颜色始终不透明。
  final bool supportsOpacity = true,

  /// 每次打开时默认展示的调色方式。
  final IosColorPickerMode initialMode = .grid,

  /// 调色器文案。取消和确认按钮分别由 [cancelText]、[confirmText] 设置。
  final IosColorPickerLabels labels = const .new(),
}) extends PickerField<Color> {
  Color get _preview => style?.iconColor ?? const .new(0xff007aff);

  @override
  Color resolve(Color? requested) {
    final color = requested ?? _preview;
    return supportsOpacity ? color : color.withValues(alpha: 1);
  }

  @override
  Object get pickerConfiguration => (supportsOpacity, _preview);

  @override
  String format(Color value) => '${value.toHex().toUpperCase()}${value.a < 1 ? ' ${(value.a * 100).round()}%' : ''}';

  @override
  PickerFieldState<Color> createState() => _ColorWellState();
}

class _ColorWellState extends PickerFieldState<Color> with IosPickerSheet<Color> {
  @override
  IosColorWell get widget => super.widget as IosColorWell;

  @override
  bool get openLarge => true;

  @override
  Widget build(BuildContext context) => buildTrigger(
    context,
    style: Style(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      minWidth: 44,
      minHeight: 44,
      borderRadius: .circular(999),
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onTap: const .new(opacity: .68),
      onDisabled: const .new(opacity: .4),
      onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2)),
    ).merge(widget.style),
    child: ColorSample(color: widget.resolve(value), diameter: widget.style?.iconSize ?? 32, ring: true),
  );

  @override
  Widget buildPanel(BuildContext context, PickerSession<Color> session) => Center(
    child: Div(
      style: const .new(maxWidth: 440, padding: .fromLTRB(6, 6, 6, 18)),
      child: IosColorPicker(
        value: session.value,
        onChanged: session.select,
        supportsOpacity: widget.supportsOpacity,
        initialMode: widget.initialMode,
        labels: widget.labels,
      ),
    ),
  );
}
