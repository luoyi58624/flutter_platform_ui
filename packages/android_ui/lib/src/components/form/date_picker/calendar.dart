part of 'index.dart';

/// 分页、范围和键盘由基础月历处理，这里只提供 Material 的标题和圆形日期格。
class _Calendar extends Calendar {
  _Calendar({
    required this.width,
    required this.cellSize,
    super.key,
    required super.first,
    required super.last,
    required super.selected,
    required super.onSelect,
    required this.labels,
    required this.ink,
    required this.accent,
    required this.onAccent,
    required this.shade,
  }) : super(weekStart: labels?.firstDayOfWeekIndex ?? 0, monthPadding: const .symmetric(horizontal: 8));

  final material.MaterialLocalizations? labels;
  final double width, cellSize;
  final Color ink, accent, onAccent, shade;
  final _today = DatePicker.day(DateTime.now());

  @override
  Widget buildHeader(
    BuildContext context,
    DateTime cursor, {
    required bool years,
    required VoidCallback toggleYears,
    required VoidCallback? previous,
    required VoidCallback? next,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    final month = labels == null || width - 152 < (zh ? 72 : 126) * scale
        ? '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}'
        : labels!.formatMonthYear(cursor);
    final secondary = ink.withValues(alpha: .65);
    final toggleEvent = Button.wrapEvent(onTap: (_) => toggleYears());
    final toolbar = SizedBox(
      height: 56,
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: Div(
                event: toggleEvent,
                semantics: Button.wrapSemantics(onTap: toggleEvent?.onTap),
                style: .new(
                  widthFactor: 1,
                  height: 48,
                  alignment: .centerStart,
                  padding: const .symmetric(horizontal: 16),
                  cursor: SystemMouseCursors.click,
                  borderRadius: .circular(4),
                  onFocusVisible: .new(bgColor: ink.withValues(alpha: .10)),
                ),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: .scaleDown,
                        child: Text(
                          month,
                          semantics: .new(expanded: years),
                          style: const .new(fontSize: 14, fontWeight: .w500, maxLines: 1),
                        ),
                      ),
                    ),
                    Icon(years ? material.Icons.arrow_drop_up : material.Icons.arrow_drop_down, color: secondary),
                  ],
                ),
              ).withRipple(color: ink, opacity: .12),
            ),
            if (!years)
              for (final prev in [true, false])
                AndroidIconButton(
                  style: .new(iconColor: secondary),
                  tooltip: prev
                      ? labels?.previousMonthTooltip ?? 'Previous month'
                      : labels?.nextMonthTooltip ?? 'Next month',
                  icon: prev ? material.Icons.chevron_left : material.Icons.chevron_right,
                  disabled: (prev ? previous : next) == null,
                  onTap: (_) => (prev ? previous : next)?.call(),
                ),
          ],
        ),
      ),
    );
    return Column(mainAxisSize: .min, children: [toolbar, if (!years) _weekdays()]);
  }

  Widget _weekdays() {
    final names = labels?.narrowWeekdays ?? const ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return SizedBox(
      height: 32,
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    names[(i + weekStart) % 7],
                    style: .new(fontSize: 12, fontWeight: .w500, color: ink.withValues(alpha: .65)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget buildCell(DateTime date, {required bool year, required bool focused, required VoidCallback? activate}) {
    final text = year ? labels?.formatYear(date) ?? '${date.year}' : labels?.formatDecimal(date.day) ?? '${date.day}';
    final label = year ? text : labels?.formatFullDate(date) ?? date.toIso8601String().split('T').first;
    final current = year ? date.year == _today.year : date == _today;
    final chosen = year ? date.year == selected.year : date == selected;
    final width = year ? (this.width / 3 - 8).clamp(0.0, 72.0) : ((this.width - 16) / 7).clamp(0.0, cellSize);
    final enabled = activate != null;
    final color = !enabled
        ? ink.withValues(alpha: .38)
        : chosen
        ? onAccent
        : current
        ? accent
        : ink;
    Color overlay(double alpha) =>
        chosen ? Color.alphaBlend(shade.withValues(alpha: alpha), accent) : color.withValues(alpha: alpha);
    return Div(
      style: .new(
        width: width,
        height: width.clamp(0, cellSize),
        alignment: .center,
        borderRadius: .circular(cellSize / 2),
        cursor: enabled ? SystemMouseCursors.click : null,
        bgColor: chosen
            ? accent
            : focused
            ? overlay(.1)
            : null,
        outline: focused || current && enabled && !chosen
            ? .new(outlineColor: color, outlineOffset: -1, outlineWidth: focused ? 2 : 1)
            : null,
      ),
      event: activate == null ? null : .new(onTap: (_) => activate()),
      semantics: .new(
        container: true,
        properties: .new(
          focused: enabled ? focused : null,
          label: label,
          button: true,
          selected: chosen,
          enabled: enabled,
          onTap: activate,
        ),
      ),
      child: ExcludeSemantics(
        child: Text(
          text,
          style: .new(fontSize: year ? 16 : 14, color: color, maxLines: 1),
        ),
      ),
    ).withRipple(color: chosen ? shade : color, hoverOpacity: .08, opacity: .12);
  }
}
