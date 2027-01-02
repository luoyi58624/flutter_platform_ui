part of 'calendar.dart';

/// 整份编辑草稿都留在对话框内。日期、时间选择器的局部确认不会提前改写托盘日程。
class const _Appointment({
  required final DesktopSession session,
  required final DateTime day,
  final AgendaEvent? event,
  final int? hour,
}) extends StatefulWidget {
  @override
  State<_Appointment> createState() => _AppointmentState();
}

class _AppointmentState extends State<_Appointment> {
  DesktopSession get s => widget.session;
  AgendaEvent? get old => widget.event;
  late final title = ValueNotifier(old?.title ?? '');
  late final place = ValueNotifier(old?.place ?? '');
  late final notes = ValueNotifier(old?.notes ?? '');
  late DateTime date = old?.day ?? widget.day;
  late bool allDay = old?.allDay ?? widget.hour == null;
  late bool work = old?.work ?? false;
  late bool remind = old?.remind ?? false;
  late Duration time = old?.time ?? Duration(hours: widget.hour ?? 9);
  late Duration length = old?.length ?? const Duration(hours: 1);
  final focus = FocusNode(debugLabel: '事件名称');
  String? error;
  static const lengths = {
    15: '15 分钟',
    30: '30 分钟',
    45: '45 分钟',
    60: '1 小时',
    90: '1 小时 30 分钟',
    120: '2 小时',
    180: '3 小时',
    240: '4 小时',
    480: '8 小时',
  };

  @override
  void dispose() {
    title.dispose();
    place.dispose();
    notes.dispose();
    focus.dispose();
    super.dispose();
  }

  void _save() {
    if (title.value.trim().isEmpty) {
      setState(() => error = '请填写事件名称。');
      focus.requestFocus();
      return;
    }
    try {
      final entry = s.calendar.save(
        previous: old,
        date: date,
        title: title.value,
        place: place.value,
        notes: notes.value,
        work: work,
        time: allDay ? null : time,
        length: length,
        remind: remind,
      );
      Navigator.pop(context, entry.day);
    } on StateError catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _delete() async {
    final yes = await WinDialog.confirm(
      context,
      title: '删除事件',
      message: '确定要删除“${old!.title}”吗？',
      accept: '删除',
      destructive: true,
    );
    if (!yes || !mounted) return;
    if (s.calendar.remove(old!)) {
      Navigator.pop(context, old!.day);
    } else {
      setState(() => error = '事件已经更改。');
    }
  }

  @override
  Widget build(BuildContext context) => WinDialog(
    title: old == null ? '新建事件' : '编辑事件',
    actions: [
      Button(key: const ValueKey('event-save'), type: .primary, onTap: (_) => _save(), child: '保存'),
      if (old != null) Button(key: const ValueKey('event-delete'), onTap: (_) => _delete(), child: '删除'),
      Button(onTap: (_) => Navigator.pop(context), child: '取消'),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (error != null) ...[WinInfoBar(error!, severity: .warning), const SizedBox(height: 10)],
        Input(
          key: const ValueKey('event-title'),
          modelValue: title,
          focusNode: focus,
          placeholder: '事件名称',
          autofocus: true,
          themeData: WinInputThemeData(error: error != null),
          maxLength: 160,
          onChanged: (_) {
            if (error != null) setState(() => error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 14),
        Input(
          key: const ValueKey('event-place'),
          modelValue: place,
          placeholder: '位置',
          themeData: WinInputThemeData(prefix: const WinIcon(.pin, size: 16)),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 196,
              child: DatePicker(
                key: const ValueKey('event-date'),
                value: date,
                style: .new(
                  vars: {
                    Tokens.picker: WinPickerThemeData(today: s.localNow, firstWeekday: s.prefs.firstDayMonday ? 1 : 7),
                  },
                ),

                onChanged: (v) {
                  if (v != null) setState(() => date = v);
                },
              ),
            ),
            Checkbox.toggle(
              key: const ValueKey('event-day'),
              value: allDay,
              label: '全天',
              onChanged: (v) => setState(() => allDay = v),
            ),
          ],
        ),
        if (!allDay) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 144,
                child: TimePicker(
                  key: const ValueKey('event-time'),
                  value: time,
                  onChanged: (v) {
                    if (v != null) setState(() => time = v);
                  },
                ),
              ),
              SizedBox(
                width: 176,
                child: Select<int>(
                  value: length.inMinutes,
                  semanticLabel: '持续时间',
                  options: [for (final entry in lengths.entries) SelectOption(value: entry.key, label: entry.value)],
                  onChanged: (v) {
                    if (v != null) setState(() => length = Duration(minutes: v));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Checkbox.toggle(
            key: const ValueKey('event-alert'),
            style: const Style(alignment: AlignmentDirectional.centerStart),
            value: remind,
            label: '开始时在示例桌面中提醒',
            onChanged: (v) => setState(() => remind = v),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 24,
          runSpacing: 10,
          children: [
            for (final value in [false, true])
              Radio.toggle(
                toggleable: false,
                key: ValueKey('event-kind-$value'),
                value: work == value,
                label: value ? '工作' : '个人',
                onChanged: (_) => setState(() => work = value),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Input.textarea(
          key: const ValueKey('event-notes'),
          modelValue: notes,
          minLine: 3,
          maxLine: 3,
          placeholder: '添加备注',
        ),
      ],
    ),
  );
}
