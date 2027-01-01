import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 横纵两个滑块、微调框和进度显示共享同一个数值。
class const LevelSample({super.key}) extends StatefulWidget {
  @override
  State<LevelSample> createState() => _Levels();
}

class _Levels extends State<LevelSample> {
  double _value = 62;
  bool _busy = false, _locked = false;

  void _update(num? value) {
    if (value == null || value == _value || value < 0 || value > 100) return;
    setState(() => _value = value.toDouble());
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('数值与滑块', [
        Row(
          spacing: 18,
          children: [
            SizedBox(
              width: 40,
              height: 132,
              child: Slider<double>(
                orientation: .vertical,
                value: _value,
                step: 1,
                disabled: _locked,
                onChanged: _update,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                spacing: 14,
                children: [
                  DemoField(
                    '完成比例',
                    InputNumber(
                      key: const ValueKey('level-number'),
                      value: _value,
                      min: 0,
                      max: 100,
                      step: 1,
                      precision: 0,
                      unit: '%',
                      onChanged: _update,
                      disabled: _locked,
                    ),
                  ),
                  Slider<double>(
                    key: const ValueKey('level-slider'),
                    value: _value,
                    step: 1,
                    disabled: _locked,
                    onChanged: _update,
                  ),
                  Checkbox.toggle(label: '锁定数值', value: _locked, onChanged: (v) => setState(() => _locked = v)),
                ],
              ),
            ),
          ],
        ),
      ]),
      DemoGroup('进度指示器', [
        Row(
          spacing: 16,
          children: [
            Progress.circle(max: 1, value: _busy ? null : _value / 100, style: .new(width: 42, height: 42)),
            Expanded(
              child: Progress(max: 1, value: _busy ? null : _value / 100, style: .new(height: 15)),
            ),
            Text(_busy ? '等待…' : '${_value.round()}%'),
          ],
        ),
        Switch(label: '不确定进度', value: _busy, onChanged: (v) => setState(() => _busy = v)),
      ]),
    ],
  );
}

/// 选择日期或时间只改变草稿。打开日历和弹层看到的是同一个日期。
class const DateSample({super.key}) extends StatefulWidget {
  @override
  State<DateSample> createState() => _Dates();
}

class _Dates extends State<DateSample> {
  final _today = DateTime(2026, 12, 15);
  late DateTime _date = _today;
  Duration _time = const .new(hours: 9, minutes: 30);
  bool _sunday = false;
  int get _first => _sunday ? DateTime.sunday : DateTime.monday;

  @override
  Widget build(BuildContext context) => DemoPair(
    DemoGroup('月历', [
      Div(
        style: .new(
          vars: {Tokens.picker: WinPickerThemeData(today: _today, firstWeekday: _first, itemStyle: .new(height: 34))},
        ),
        child: WinCalendar(
          value: _date,

          hasEvent: (v) => v.weekday == DateTime.friday,
          onChanged: (v) => setState(() => _date = v),
        ),
      ),
      Checkbox.toggle(label: '一周从星期日开始', value: _sunday, onChanged: (v) => setState(() => _sunday = v)),
    ]),
    DemoGroup('日期与时间', [
      const Text('会议日期'),
      DatePicker(
        value: _date,
        style: .new(
          vars: {Tokens.picker: WinPickerThemeData(today: _today, firstWeekday: _first)},
        ),

        onChanged: (v) => setState(() => _date = v ?? _date),
      ),
      const Text('开始时间'),
      TimePicker(value: _time, minuteStep: 5, onChanged: (v) => setState(() => _time = v ?? _time)),
      WinInfoBar(
        '${_date.year} 年 ${_date.month} 月 ${_date.day} 日  ${_time.inHours}:${(_time.inMinutes % 60).toString().padLeft(2, '0')}',
      ),
      WinHyperlink('回到今天', onPressed: () => setState(() => _date = _today)),
    ]),
    minColumn: 264,
  );
}

/// 色板和自定义颜色框。编辑未确认时不替换已提交的预览。
class const PaletteSample({super.key}) extends StatefulWidget {
  @override
  State<PaletteSample> createState() => _Palette();
}

class _Palette extends State<PaletteSample> {
  Color _value = const .new(0xff0078d4);
  bool _alpha = false;

  Future<void> _custom() async {
    final choice = await WinColorPicker.show(context, initial: _value, alpha: _alpha);
    if (choice != null && mounted) setState(() => _value = choice);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('标准颜色', [
        Center(
          child: WinColorPalette(value: _value, size: 38, onChanged: (v) => setState(() => _value = v)),
        ),
        DemoCommands([
          Button(key: const ValueKey('custom-color'), onTap: (_) => _custom(), child: '自定义颜色…'),
          Checkbox.toggle(
            label: '允许透明度',
            value: _alpha,
            onChanged: (v) => setState(() {
              _alpha = v;
              if (!v) _value = _value.withValues(alpha: 1);
            }),
          ),
        ]),
      ]),
      DemoGroup('预览', [
        Row(
          spacing: 14,
          children: [
            Div(style: .new(width: 56, height: 32, bgColor: _value)),
            Expanded(child: DemoLine('#${_value.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}')),
            Progress.circle(max: 1, value: .8, color: _value),
          ],
        ),
        Progress(
          max: 1,
          value: .72,
          color: _value,
          style: .new(height: 10, border: .all(borderWidth: 0)),
        ),
      ]),
    ],
  );
}
