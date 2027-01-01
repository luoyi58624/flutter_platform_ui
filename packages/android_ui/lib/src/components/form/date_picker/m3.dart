part of 'index.dart';

extension on AndroidDatePickerState {
  /// M3 标题和日历共用弹窗表面，分隔线随横屏标题换到侧边。
  Widget _m3Header(BuildContext context, DateTime day, {required bool side}) {
    final vars = Div.of(context);
    final labels = Localizations.of<material.MaterialLocalizations>(context, material.MaterialLocalizations);
    final direction = Directionality.of(context);
    final label =
        labels?.datePickerHelpText ??
        (Localizations.maybeLocaleOf(context)?.languageCode == 'zh' ? '选择日期' : 'Select date');
    final line = BorderSide(borderWidth: 1, borderColor: vars.dividerColor);
    return Div(
      style: .new(
        alignment: .centerStart,
        direction: direction,
        padding: side ? const .symmetric(horizontal: 16) : const .fromLTRB(24, 16, 24, 12),
        border: !side
            ? .only(borderBottom: line)
            : direction == .ltr
            ? .only(borderRight: line)
            : .only(borderLeft: line),
      ),
      child: Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Div(
            style: .new(fontSize: 14, lineHeight: 20 / 14, color: vars.iconColor, fontWeight: .w500),
            child: label,
          ),
          FittedBox(
            fit: .scaleDown,
            child: Div(
              style: .new(fontSize: side ? 24 : 32, lineHeight: 40 / 32, color: vars.textColor, softWrap: false),
              child: labels?.formatMediumDate(day) ?? widget.format(day),
            ),
          ),
        ],
      ),
    );
  }
}
