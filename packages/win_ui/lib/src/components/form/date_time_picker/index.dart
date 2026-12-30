import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/cores.dart' show ComponentProvider, Div, Text;
import 'package:core_widgets/style.dart' as core show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';
import '../../../windows/dialog/index.dart';
import '../../basic/button/index.dart';
import '../calendar/index.dart';
import '../input_frame/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// 带月历的日期输入。日期上下界都含端点；翻月、年、选择日期只改变草稿。
/// 确认后才通过 [onChanged] 提交，Esc、取消、外部改值或更改边界均丢弃草稿。
class WinDatePicker extends base.DatePicker with _WindowsPicker<DateTime> {
  WinDatePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.disabled,
    super.readOnly,
    super.focusNode,
    super.autofocus,
    super.placeholder = '选择日期',
    super.semanticLabel,
    super.confirmText = '确定',
    super.cancelText = '取消',
    super.style,
    this.today,
    this.firstWeekday = DateTime.monday,
  }) : assert(firstWeekday >= 1 && firstWeekday <= 7);

  /// 用于“今天”的标记以及空值打开时的初选位置。默认取本地时钟。
  final DateTime? today;
  final int firstWeekday;

  @override
  WinSymbol get _icon => .calendar;
  @override
  String get _title => '选择日期';
  @override
  DateTime resolve(DateTime? requested) => super.resolve(requested ?? today);
  @override
  String format(DateTime value) => super.format(value).replaceAll('-', '/');

  @override
  Widget buildPanel(BuildContext context, base.PickerSession<DateTime> session) {
    final range = bounds(session.initial);
    return WinCalendar(
      autofocus: true,
      min: range.first,
      max: range.last,
      today: today,
      value: session.value,
      onChanged: session.select,
      firstWeekday: firstWeekday,
      rowHeight: MediaQuery.sizeOf(context).height < 485 ? 30 : 38,
    );
  }
}

/// 当日时间选择框。使用 Duration 表示从当日零点开始的时间，避免混入时区。
/// 步长、合法组合与空范围来自基础字段，预览和最终提交使用同一套边界解析。
class WinTimePicker extends base.TimePicker with _WindowsPicker<Duration> {
  WinTimePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.min,
    super.max,
    super.hourStep,
    super.minuteStep,
    super.secondStep,
    super.showSeconds,
    super.disabled,
    super.readOnly,
    super.focusNode,
    super.autofocus,
    super.placeholder = '选择时间',
    super.semanticLabel,
    super.confirmText = '确定',
    super.cancelText = '取消',
    super.style,
  });

  @override
  WinSymbol get _icon => .clock;
  @override
  String get _title => '选择时间';

  @override
  Widget buildPanel(BuildContext context, base.PickerSession<Duration> session) {
    final data = resolveParts(session.value)!;
    final skin = ControlSkin.of(context);
    final short = MediaQuery.sizeOf(context).height < 510 || MediaQuery.textScalerOf(context).scale(14) > 21;
    return base.Picker<int>(
      value: data.selected,
      columnLabels: (ComponentProvider.of(context) as WinComponents).labels == .english
          ? ['Hour', 'Min', if (showSeconds) 'Sec']
          : ['时', '分', if (showSeconds) '秒'],
      columns: [
        for (final choices in data.columns)
          [for (final value in choices) base.PickerOption(value: value, label: value.toString().padLeft(2, '0'))],
      ],
      autofocus: true,
      visibleItemCount: short ? 3 : 5,
      onChanged: (values) => session.select(base.TimePicker.duration(values)),
      labelStyle: core.Style(color: skin.ink, fontSize: 14),
      itemStyle: core.Style(
        color: skin.ink,
        fontSize: 18,
        onHover: core.Style(bgColor: skin.ink.withValues(alpha: .09)),
        onTap: core.Style(bgColor: skin.ink.withValues(alpha: .18)),
        onSelected: core.Style(color: skin.onAccent, bgColor: skin.accent),
        onFocusVisible: skin.focus,
      ),
    );
  }
}

/// 共用输入框轮廓与确认路由，字段仍只有基础层的一个焦点和一次会话。
mixin _WindowsPicker<T extends Object> on base.PickerField<T> {
  WinSymbol get _icon;
  String get _title;

  @override
  Widget buildTrigger(BuildContext context, base.PickerFieldState<T> state) {
    final frame = InputFrame(context, style, error: state.validationError != null, readOnly: readOnly);
    return state.buildTrigger(
      context,
      style: frame.frame.merge(core.Style(cursor: SystemMouseCursors.basic, userSelect: .none)),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            // 禁用也可能来自无可选日期。读取触发器已经解析的文字色，不再求一次候选范围。
            final face = Div.of(context);
            final text = face.textStyle;
            final hint = state.value == null && !face.isDisabled;
            return Row(
              children: [
                Expanded(
                  child: Text(
                    state.displayText,
                    style: .new(color: hint ? frame.hint : text.color, maxLines: 1, textOverflow: .ellipsis),
                  ),
                ),
                if (box.maxWidth >= 44) ...[const SizedBox(width: 6), WinIcon(_icon, size: 15, color: text.color)],
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Future<bool> showPicker(BuildContext context, base.PickerSession<T> session) async {
    final fluent = WinFluent.of(context);
    return await WinDialog.show<bool>(
          context,
          width: 378,
          builder: (dialog) => WinFluent(
            enabled: fluent,
            child: WinDialog(
              title: semanticLabel ?? _title,
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
              actions: [
                WinButton(primary: true, onTap: (_) => Navigator.pop(dialog, true), child: confirmText),
                WinButton(onTap: (_) => Navigator.pop(dialog, false), child: cancelText),
              ],
              child: session.build((context, _) => buildPanel(context, session)),
            ),
          ),
        ) ==
        true;
  }
}
