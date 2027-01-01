import 'package:core_widgets/base_widgets.dart'
    show
        Button,
        DatePickerState,
        PickerField,
        PickerFieldState,
        PickerOption,
        PickerSession,
        PickerThemeData,
        Tokens,
        TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../../presentation/sheet/index.dart';
import '../../skin/index.dart';
import '../calendar/index.dart';
import '../color_picker/index.dart';
import '../picker/index.dart';

/// 确认式单选字段。只有点完成才把滚轮草稿写入模型；取消、下拉和外部改值不提交。
class IosPickerField<T extends Object> extends PickerField<T> {
  /// 候选全部禁用或为空时字段不可打开。已绑定的无效值仅回退显示，不触发写入。
  const IosPickerField({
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
        weekStart: themeData.weekStart ?? 0,
        value: session.value,
        onChanged: session.select,
      );
    }
    return IosDatePicker(minimumDate: first, maximumDate: last, value: session.value, onChanged: session.select);
  }
}

/// 颜色选择按钮。点击打开带临时草稿的 Sheet，只有点确认才更新模型或表单。
class IosColorWell extends PickerField<Color> {
  /// [value] 与 [modelValue] 二选一。未选颜色时使用 [defaultColor] 预览。
  const IosColorWell({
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
  final IosColorPickerMode initialMode;

  /// 调色器文案。取消和确认按钮分别由 [cancelText]、[confirmText] 设置。
  final IosColorPickerLabels labels;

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
  String format(Color value) => '#${IosColorPicker.hex(value)}${value.a < 1 ? ' ${(value.a * 100).round()}%' : ''}';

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
    child: ColorSample(color: widget.resolve(value), diameter: widget.diameter, ring: true),
  );

  @override
  Widget buildPanel(BuildContext context, PickerSession<Color> session) => Center(
    child: Div(
      style: const .new(maxWidth: 440),
      child: Padding(
        padding: const .fromLTRB(6, 6, 6, 18),
        child: IosColorPicker(
          value: session.value,
          onChanged: session.select,
          supportsOpacity: widget.supportsOpacity,
          initialMode: widget.initialMode,
          labels: widget.labels,
        ),
      ),
    ),
  );
}

/// 确认式字段复用基础层的会话失效、焦点和输入法交接；不额外缓存一份业务值。
mixin IosPickerSheet<T extends Object> on PickerFieldState<T> {
  /// 日历与调色器需要完整的打开高度。
  bool get openLarge => false;

  /// 业务仅提供通用标题或选项外观时，不丢失平台面板设置。
  late IosPickerThemeData themeData;

  @override
  Widget build(BuildContext context) {
    // Sheet 可以在字段退场后重建，不能在面板里重新查找字段的祖先。
    themeData = const IosPickerThemeData()
        .merge(StyleContext(context).getVar<PickerThemeData>(Tokens.picker))
        .merge(widget.style?.vars?[Tokens.picker] as PickerThemeData?);
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    return buildTrigger(
      context,
      style: Style(
        minHeight: 42,
        padding: const .symmetric(horizontal: 13, vertical: 7),
        borderRadius: .circular(skin.fieldRadius),
        bgColor: vars.textColor.withValues(alpha: .065),
        fontSize: 17,
        color: value == null ? vars.textColor.withValues(alpha: .6) : vars.primary,
        maxLines: 1,
        textOverflow: .ellipsis,
        alignment: .center,
        userSelect: .none,
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onDisabled: const .new(opacity: .4),
        onTap: const .new(opacity: .62),
        onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
      ).merge(widget.style),
    );
  }

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<T> session) async {
    final cancelText = widget.cancelText ?? '取消';
    final confirmText = widget.confirmText ?? '完成';
    final accepted = await IosSheet.show<bool>(
      context,
      detents: const {.medium, .large},
      initialDetent: openLarge ? .large : .medium,
      barrierLabel: cancelText,
      builder: (context) => Column(
        children: [
          Padding(
            padding: const .fromLTRB(12, 0, 12, 6),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Flexible(
                  child: Button(onTap: (_) => IosSheet.pop(context, false), child: cancelText),
                ),
                Flexible(
                  child: Button(variant: .flat, onTap: (_) => IosSheet.pop(context, true), child: confirmText),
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
                return openLarge ? Scroll(primary: false, children: [content]) : Center(child: content);
              }),
            ),
          ),
        ],
      ),
    );
    return accepted == true;
  }
}
