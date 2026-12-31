import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Calendar, DatePicker, PickerFieldState, PickerSession;
import 'package:material_ui/material_ui.dart' as material show Icons, MaterialLocalizations;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../../basic/icon_button/index.dart';
import '../picker_appearance.dart';

part 'calendar.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 日期字段。版本只改变标题、日期格和输入外观，确认才写回业务值。
class AndroidDatePicker extends DatePicker {
  AndroidDatePicker({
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
    super.placeholder,
    super.semanticLabel,
    super.style,
    this.themeData,
    this.error = false,
  });

  /// 与文本、数值及其他选择字段共用填充/描边配置。
  final InputThemeData? themeData;

  /// 外部错误只改变描边，不创建额外的错误文案。
  final bool error;

  @override
  Widget buildTrigger(BuildContext context, PickerFieldState<DateTime> state) => PickerAppearance.build(
    context,
    state,
    icon: material.Icons.date_range,
    style: style,
    themeData: themeData,
    error: error,
  );

  @override
  Future<bool> showPicker(BuildContext context, PickerSession<DateTime> session) =>
      PickerAppearance.show(context, this, session, sideHeader: (context, day) => _header(context, day, side: true));

  Widget _header(BuildContext context, DateTime day, {bool side = false}) =>
      context.useM3 ? _m3Header(context, day, side: side) : _m2Header(context, day, side: side);

  @override
  Widget buildPanel(BuildContext context, PickerSession<DateTime> session) {
    final vars = Div.of(context);
    final day = session.value;
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final side = context.dependOnInheritedWidgetOfExactType<PickerViewport>()?.side ?? false;
    final surface = vars.currentBgColor;
    final ink = AndroidContrast.readableInk(vars.currentColor, surface);
    final m3 = context.useM3;
    final primary = Color.alphaBlend(vars.primary, surface);
    // M3 选中圆点直接使用主色。M2 还需保证反色悬停时能区分“今天”的数字。
    final accent = m3
        ? primary
        : AndroidContrast.readableInk(primary, Color.alphaBlend(ink.withValues(alpha: .12), surface));
    final onAccent = m3 ? vars.onFill(accent) : PickerAppearance.onColor(vars, accent);
    final (:first, :last) = bounds(session.initial);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (!side) _header(context, day),
        Div(
          key: const ValueKey('month-grid'),
          style: .new(height: 340, direction: Directionality.of(context), color: ink, userSelect: .none),
          child: LayoutBuilder(
            builder: (_, box) => MediaQuery.withClampedTextScaling(
              maxScaleFactor: (((box.maxWidth - 16) / 7 - 4) / 28).clamp(1.0, 1.5),
              child: _Calendar(
                key: const ValueKey('month-calendar'),
                cellSize: m3 ? 40 : 36,
                width: box.maxWidth,
                first: first,
                last: last,
                selected: day,
                onSelect: session.select,
                labels: labels,
                ink: ink,
                accent: accent,
                onAccent: onAccent,
                shade: m3
                    ? onAccent
                    : onAccent == vars.black
                    ? vars.white
                    : vars.black,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
