part of 'pages.dart';

extension _Time on _Page {
  static const _follow = -2000;
  static const _zones = {
    _follow: '跟随系统',
    -720: '(UTC-12:00) 国际日期变更线西',
    -660: '(UTC-11:00) 协调世界时 -11',
    -600: '(UTC-10:00) 夏威夷',
    -570: '(UTC-09:30) 马克萨斯群岛',
    -540: '(UTC-09:00) 阿拉斯加',
    -480: '(UTC-08:00) 太平洋时间',
    -420: '(UTC-07:00) 山地时间',
    -360: '(UTC-06:00) 中部时间',
    -300: '(UTC-05:00) 东部时间',
    -240: '(UTC-04:00) 大西洋时间',
    -210: '(UTC-03:30) 纽芬兰',
    -180: '(UTC-03:00) 巴西利亚',
    -120: '(UTC-02:00) 协调世界时 -02',
    -60: '(UTC-01:00) 佛得角群岛',
    0: '(UTC) 协调世界时',
    60: '(UTC+01:00) 柏林、巴黎、罗马',
    120: '(UTC+02:00) 开罗、雅典',
    180: '(UTC+03:00) 莫斯科、伊斯坦布尔',
    210: '(UTC+03:30) 德黑兰',
    240: '(UTC+04:00) 阿布扎比',
    270: '(UTC+04:30) 喀布尔',
    300: '(UTC+05:00) 伊斯兰堡',
    330: '(UTC+05:30) 新德里、孟买',
    345: '(UTC+05:45) 加德满都',
    360: '(UTC+06:00) 达卡',
    390: '(UTC+06:30) 仰光',
    420: '(UTC+07:00) 曼谷、河内、雅加达',
    480: '(UTC+08:00) 北京，重庆，香港特别行政区，乌鲁木齐',
    525: '(UTC+08:45) 尤克拉',
    540: '(UTC+09:00) 东京、大阪、首尔',
    570: '(UTC+09:30) 阿德莱德',
    600: '(UTC+10:00) 堪培拉、悉尼',
    630: '(UTC+10:30) 豪勋爵岛',
    660: '(UTC+11:00) 所罗门群岛',
    720: '(UTC+12:00) 奥克兰、惠灵顿',
    765: '(UTC+12:45) 查塔姆群岛',
    780: '(UTC+13:00) 努库阿洛法',
    840: '(UTC+14:00) 圣诞岛',
  };

  /// 日期和时间各有自己的可取消草稿。外层确认以前不修改托盘和其他窗口的时钟。
  Future<void> _setDate() async {
    final now = session.localNow;
    var day = now;
    var time = Duration(hours: now.hour, minutes: now.minute, seconds: now.second);
    final value = await WinDialog.show<DateTime>(
      context,
      width: 406,
      builder: (dialog) => WinFluent(
        child: WinDialog(
          title: '更改日期和时间',
          actions: [
            Button(
              type: .primary,
              onTap: (_) => Navigator.pop(dialog, DateTime(day.year, day.month, day.day).add(time)),
              child: '更改',
            ),
            Button(onTap: (_) => Navigator.pop(dialog), child: '取消'),
          ],
          child: group([
            note('日期', bottom: 6),
            block(
              StatefulBuilder(
                builder: (_, update) => DatePicker(
                  value: day,
                  style: .new(
                    vars: {
                      Tokens.picker: WinPickerThemeData(
                        today: now,
                        firstWeekday: prefs.firstDayMonday ? DateTime.monday : DateTime.sunday,
                      ),
                    },
                  ),
                  min: .new(1900),
                  max: .new(2099, 12, 31),
                  onChanged: (v) {
                    if (v != null) update(() => day = v);
                  },
                ),
              ),
            ),
            note('时间（24 小时制）', bottom: 6),
            block(
              StatefulBuilder(
                builder: (_, update) => TimePicker(
                  value: time,
                  secondStep: 1,
                  onChanged: (v) {
                    if (v != null) update(() => time = v);
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
    if (mounted && value != null && !prefs.automaticTime) prefs.setClock(value, session.now());
  }

  List<Widget> date() => [
    heading('当前日期和时间', first: true),
    block(
      ShellClock(
        seconds: true,
        builder: (now) => Text(
          '${ShellClock.time(now, seconds: true, hour24: prefs.hour24)}  ${ShellClock.longDate(now)}',
          style: .new(fontSize: 18, lineHeight: 1.4),
        ),
      ),
    ),
    toggle('自动设置时间', prefs.automaticTime, prefs.setAutomaticTime, id: 'clock-auto'),
    toggle(
      '自动设置时区',
      prefs.utcOffset == null,
      (v) => change(() {
        final offset = session.now().timeZoneOffset.inMinutes;
        prefs.utcOffset = v
            ? null
            : _zones.containsKey(offset)
            ? offset
            : 0;
      }),
      id: 'zone-auto',
    ),
    heading('手动设置日期和时间'),
    button('更改', prefs.automaticTime ? null : _setDate, id: 'clock-change'),
    select<int>(
      '时区',
      prefs.utcOffset ?? _follow,
      _zones,
      (v) => change(() => prefs.utcOffset = v == _follow ? null : v),
      width: 460,
      id: 'clock-zone',
    ),
    note('示例时钟按固定的 UTC 偏移显示，不应用夏令时。不更改计算机的系统时间。', weak: true),
    heading('任务栏时钟'),
    toggle('在任务栏中显示秒', prefs.seconds, (v) => change(() => prefs.seconds = v), id: 'clock-seconds'),
    toggle('显示日期', prefs.showDate, (v) => change(() => prefs.showDate = v), id: 'clock-date'),
    to(.region, label: '更改日期和时间格式'),
    link('打开日历', () => session.launch(.calendar)),
  ];

  List<Widget> region() {
    final now = session.localNow;
    return [
      heading('区域格式', first: true),
      note('这里的格式会用于任务栏、锁屏和日历。', weak: true),
      select<bool>(
        '每周的第一天',
        prefs.firstDayMonday,
        const {true: '星期一', false: '星期日'},
        (v) => change(() => prefs.firstDayMonday = v),
        id: 'week-first',
      ),
      select<String>(
        '短日期',
        prefs.dateSeparator,
        {
          for (final sep in ['/', '-', '.']) sep: ShellClock.date(now, separator: sep),
        },
        (sep) => change(() => prefs.dateSeparator = sep),
        id: 'short-date',
      ),
      select<bool>(
        '时间格式',
        prefs.hour24,
        const {true: '24 小时制', false: '12 小时制'},
        (v) => change(() => prefs.hour24 = v),
        id: 'hour-cycle',
      ),
      heading('区域格式数据'),
      info({
        '日历': '公历',
        '短日期': ShellClock.date(now, separator: prefs.dateSeparator),
        '长日期': ShellClock.longDate(now),
        '短时间': ShellClock.time(now, hour24: prefs.hour24),
        '长时间': ShellClock.time(now, hour24: prefs.hour24, seconds: true),
      }),
      to(.date),
    ];
  }

  List<Widget> language() => [
    heading('Windows 显示语言', first: true),
    note('中文（简体，中国）', emphasis: true),
    note('模拟桌面使用简体中文。以下设置仅更改示例输入法指示器，不替换当前电脑的键盘。', weak: true),
    heading('首选语言'),
    for (final (en, label, ime) in const [(false, '中文（简体，中国）', '微软拼音'), (true, '英语（美国）', '美式键盘')])
      action(
        label,
        Text(en ? '英' : '中', style: .new(fontSize: 22)),
        () => change(() => prefs.englishInput = en),
        subtitle: ime,
        selected: prefs.englishInput == en,
        trailing: prefs.englishInput == en ? const WinIcon(.check) : null,
        id: en ? 'input-en' : 'input-cn',
      ),
    const SizedBox(height: 20),
    link('在任务栏切换语言', () => session.show(.language), icon: .keyboard),
    to(.typing, label: '输入设置'),
    to(.region),
  ];
}
