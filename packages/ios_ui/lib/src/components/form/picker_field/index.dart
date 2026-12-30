import 'package:core_widgets/base_widgets.dart'
    show DatePicker, PickerField, PickerFieldState, PickerOption, PickerSession, TimePicker;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../../app/index.dart';
import '../../../presentation/sheet/index.dart';
import '../../basic/button/index.dart';
import '../calendar/index.dart';
import '../color_picker/index.dart';
import '../picker/index.dart';

/// 确认式单选字段。只有点完成才把滚轮草稿写入模型；取消、下拉和外部改值不提交。
class CupertinoPickerField<T extends Object> extends PickerField<T> with _SheetField<T> {
  /// 候选全部禁用或为空时字段不可打开。已绑定的无效值仅回退显示，不触发写入。
  const CupertinoPickerField({
    super.key,
    required this.items,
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
  });

  /// 业务值不可重复，候选变化时请替换列表。
  final List<PickerOption<T>> items;

  @override
  T? resolve(T? requested) {
    final valid = items.where((item) => !item.disabled);
    return (valid.where((item) => item.value == requested).firstOrNull ?? valid.firstOrNull)?.value;
  }

  @override
  Object get pickerConfiguration => items;

  @override
  String format(T value) => items.where((item) => item.value == value).firstOrNull?.text ?? placeholder;

  @override
  Widget buildPanel(BuildContext context, PickerSession<T> session) =>
      CupertinoPicker<T>(items: items, value: session.value, onChanged: session.select, semanticLabel: semanticLabel);

  @override
  PickerFieldState<T> createState() => PickerFieldState<T>();
}

/// 可使用日期滚轮或内嵌月历的确认式日期字段。
class CupertinoDatePickerField extends DatePicker with _SheetField<DateTime> {
  /// 选择结果为本地零点。外部日期范围变化会使正在编辑的旧草稿失效。
  CupertinoDatePickerField({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder = '选择日期',
    super.semanticLabel,
    super.confirmText = '完成',
    super.cancelText = '取消',
    super.style,
    this.calendar = false,
    this.weekStart = 0,
    this.formatDate,
  }) : assert(weekStart >= 0 && weekStart <= 6);

  /// 以月历替代年月日滚轮，打开时直接展开全高。
  final bool calendar;

  /// 月历的起始星期，0 表示周日。
  final int weekStart;

  /// 自定义字段文本，默认按 YYYY-MM-DD 显示。
  final String Function(DateTime value)? formatDate;

  @override
  String format(DateTime value) => formatDate?.call(value) ?? super.format(value);

  @override
  Object get pickerConfiguration => (super.pickerConfiguration, calendar, weekStart);

  @override
  bool get _openLarge => calendar;

  @override
  Widget buildPanel(BuildContext context, PickerSession<DateTime> session) {
    final (:first, :last) = bounds(session.initial);
    if (calendar) {
      return CupertinoCalendar(
        minimumDate: first,
        maximumDate: last,
        weekStart: weekStart,
        value: session.value,
        onChanged: session.select,
      );
    }
    return CupertinoDatePicker(minimumDate: first, maximumDate: last, value: session.value, onChanged: session.select);
  }
}

/// 当天时间的确认式字段。合法刻度由基础时间解析器和滚轮共用。
class CupertinoTimePickerField extends TimePicker with _SheetField<Duration> {
  /// 以距零点的 Duration 表示。若范围内没有合法刻度，字段会自动禁用。
  CupertinoTimePickerField({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.showSeconds,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder = '选择时间',
    super.semanticLabel,
    super.confirmText = '完成',
    super.cancelText = '取消',
    super.style,
    int minuteInterval = 1,
    int secondInterval = 1,
    this.use24hFormat = true,
    this.labels = const .new(),
  }) : super(minuteStep: minuteInterval, secondStep: secondInterval) {
    if (60 % minuteInterval != 0 || 60 % secondInterval != 0) throw ArgumentError('时间步长须整除 60。');
  }

  /// 是否使用 24 小时制和列名称。
  final bool use24hFormat;
  final CupertinoTimePickerLabels labels;

  @override
  String format(Duration value) {
    if (use24hFormat) return super.format(value);
    final hour = value.inHours % 12;
    return '${hour == 0 ? 12 : hour}${super.format(value).substring(2)} ${value.inHours < 12 ? labels.am : labels.pm}';
  }

  @override
  Object get pickerConfiguration => (super.pickerConfiguration, use24hFormat);

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) => CupertinoTimePicker(
    minimumTime: min,
    maximumTime: max,
    minuteInterval: minuteStep,
    secondInterval: secondStep,
    showSeconds: showSeconds,
    use24hFormat: use24hFormat,
    labels: labels,
    value: session.value,
    onChanged: session.select,
  );
}

/// 颜色选择按钮。点击打开带临时草稿的 Sheet，只有点确认才更新模型或表单。
class CupertinoColorWell extends PickerField<Color> with _SheetField<Color> {
  /// [value] 与 [modelValue] 二选一。未选颜色时使用 [defaultColor] 预览。
  const CupertinoColorWell({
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
    this.defaultColor = const .new(0xff007aff),
    this.supportsOpacity = true,
    this.initialMode = .grid,
    this.labels = const .new(),
    this.diameter = 32,
  }) : assert(diameter > 0 && diameter < double.infinity);

  /// 空值时的预览色，不自动写入模型。
  final Color defaultColor;

  /// 关闭后隐藏不透明度，确认的颜色始终不透明。
  final bool supportsOpacity;

  /// 每次打开时默认展示的调色方式。
  final CupertinoColorPickerMode initialMode;

  /// 调色器文案。取消和确认按钮分别由 [cancelText]、[confirmText] 设置。
  final CupertinoColorPickerLabels labels;

  /// 色环外径。默认点击区域至少 44 点。
  final double diameter;

  @override
  Color resolve(Color? requested) {
    final color = requested ?? defaultColor;
    return supportsOpacity ? color : color.withValues(alpha: 1);
  }

  @override
  Object get pickerConfiguration => (supportsOpacity, defaultColor);

  @override
  String format(Color value) =>
      '#${CupertinoColorPicker.hex(value)}${value.a < 1 ? ' ${(value.a * 100).round()}%' : ''}';

  @override
  bool get _openLarge => true;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<Color> state) => state.buildTrigger(
    context,
    style: Style(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      minWidth: 44,
      minHeight: 44,
      borderRadius: .circular(999),
      cursor: state.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onTap: const .new(opacity: .68),
      onDisabled: const .new(opacity: .4),
      onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2)),
    ).merge(style),
    child: ColorSample(color: resolve(state.value), diameter: diameter, ring: true),
  );

  @override
  Widget buildPanel(BuildContext context, PickerSession<Color> session) => Center(
    child: Div(
      style: const .new(maxWidth: 440),
      child: Padding(
        padding: const .fromLTRB(6, 6, 6, 18),
        child: CupertinoColorPicker(
          value: session.value,
          onChanged: session.select,
          supportsOpacity: supportsOpacity,
          initialMode: initialMode,
          labels: labels,
        ),
      ),
    ),
  );

  @override
  PickerFieldState<Color> createState() => .new();
}

/// 确认式字段复用基础层的会话失效、焦点和输入法交接；不额外缓存一份业务值。
mixin _SheetField<T extends Object> on PickerField<T> {
  bool get _openLarge => false;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<T> state) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    return state.buildTrigger(
      context,
      style: Style(
        minHeight: 42,
        padding: const .symmetric(horizontal: 13, vertical: 7),
        borderRadius: .circular(modern ? 22 : 9),
        bgColor: vars.textColor.withValues(alpha: .065),
        fontSize: 17,
        color: state.value == null ? vars.textColor.withValues(alpha: .6) : vars.primary,
        maxLines: 1,
        textOverflow: .ellipsis,
        alignment: .center,
        userSelect: .none,
        cursor: state.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onDisabled: const .new(opacity: .4),
        onTap: const .new(opacity: .62),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
      ).merge(style),
    );
  }

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<T> session) async {
    final accepted = await CupertinoSheet.show<bool>(
      context,
      detents: const {.medium, .large},
      initialDetent: _openLarge ? .large : .medium,
      barrierLabel: cancelText,
      builder: (context) => Column(
        children: [
          Padding(
            padding: const .fromLTRB(12, 0, 12, 6),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Flexible(
                  child: CupertinoButton(onTap: (_) => CupertinoSheet.pop(context, false), child: cancelText),
                ),
                Flexible(
                  child: CupertinoButton.filled(onTap: (_) => CupertinoSheet.pop(context, true), child: confirmText),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const .symmetric(horizontal: 10),
              child: session.build((context, _) {
                final content = buildPanel(context, session);
                // 月历保留完整网格；滚轮由实际可用高度决定中心线，不能先按五行布局再裁掉下半部。
                return _openLarge ? Scroll(primary: false, children: [content]) : Center(child: content);
              }),
            ),
          ),
        ],
      ),
    );
    return accepted == true;
  }
}
