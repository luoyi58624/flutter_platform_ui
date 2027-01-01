import 'package:win_example/src/ui.dart';

import 'catalog.dart';
import 'clock.dart';
import 'preferences.dart';
import 'quick_actions.dart';
import 'session.dart';
import 'shell_button.dart';

/// 通知区域中的控件只修改当前示例会话，与设置应用同步。
class const TrayPanel({super.key, required final ShellPanel type}) extends StatefulWidget {
  @override
  State<TrayPanel> createState() => _TrayState();
}

class _TrayState extends State<TrayPanel> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  Color get ink => prefs.shellInk;
  Color get border => ink.withValues(alpha: .16);
  Color get link => prefs.useDarkShell ? Color.lerp(prefs.accent, const Color(0xffffffff), .54)! : prefs.accent;
  DateTime? _date;
  String? _network;
  bool _creating = false, _selectOutput = false;
  String _draft = '';

  void _settings(String page) => session.launch(.settings, page: page);
  Widget _line() => Div(
    style: .new(bgColor: border),
    child: const SizedBox(height: 1, width: double.infinity),
  );
  Widget _text(String title, VoidCallback action, {bool highlight = false}) => ShellButton(
    onPressed: action,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Div(
        style: .new(alignment: .centerLeft, width: '100%'),
        child: Text(title, style: .new(color: highlight ? link : ink, fontSize: 13)),
      ),
    ),
  );

  Widget _volume() {
    final off = prefs.muted || prefs.volume == 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShellButton(
            key: const ValueKey('tray-output'),
            height: 32,
            onPressed: () => setState(() => _selectOutput = !_selectOutput),
            child: Row(
              children: [
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _selectOutput ? '选择播放设备' : session.device.activeOutput,
                    style: .new(maxLines: 1, textOverflow: .ellipsis),
                  ),
                ),
                WinIcon(_selectOutput ? .down : .up, size: 13),
                const SizedBox(width: 10),
              ],
            ),
          ),
          if (_selectOutput) ...[
            for (final name in session.device.outputs)
              ShellButton(
                key: ValueKey('tray-output-$name'),
                selected: name == session.device.activeOutput,
                onPressed: () {
                  session.device.change(() => session.device.output = name);
                  setState(() => _selectOutput = false);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Div(
                    style: .new(alignment: AlignmentDirectional.centerStart, width: '100%'),
                    child: Text(name, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                  ),
                ),
              ),
            _text('声音设置', () => _settings('sound'), highlight: true),
            _line(),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              WinCommandButton(
                key: const ValueKey('mute'),
                style: const .new(width: 40, height: 38),
                tooltip: off ? '取消静音' : '静音',
                onPressed: () => prefs.update((p) {
                  if (p.volume == 0) {
                    p.volume = 30;
                    p.muted = false;
                  } else {
                    p.muted = !p.muted;
                  }
                }),
                child: WinIcon(off ? .mute : .volume, size: 23),
              ),
              Expanded(
                child: Slider<double>(
                  key: const ValueKey('volume'),
                  value: prefs.volume,
                  step: 1,
                  style: .new(vars: {Tokens.slider: SliderThemeData(color: link)}),
                  valueLabelDisplay: .off,
                  onChanged: (value) => prefs.update((p) {
                    p.volume = value;
                    p.muted = false;
                  }),
                ),
              ),
              SizedBox(
                width: 46,
                child: Center(child: Text('${prefs.volume.round()}', style: .new(fontSize: 20))),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _networks() {
    const names = DesktopPreferences.networks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!prefs.wifi)
          const Padding(
            padding: EdgeInsets.all(19),
            child: Text('WLAN 已关闭', style: .new(fontSize: 18)),
          )
        else
          for (final name in names)
            Builder(
              builder: (context) {
                final connected = prefs.network == name;
                final expanded = _network == name;
                return Div(
                  style: .new(bgColor: expanded ? ink.withValues(alpha: .1) : const Color(0x00000000)),
                  child: Column(
                    children: [
                      ShellButton(
                        height: 60,
                        onPressed: () => setState(() => _network = expanded ? null : name),
                        child: Row(
                          children: [
                            const SizedBox(width: 16),
                            const WinIcon(.wifi, size: 22),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(name),
                                  const SizedBox(height: 3),
                                  Text(
                                    connected ? '已连接，安全' : '安全',
                                    style: .new(fontSize: 12, color: ink.withValues(alpha: .72)),
                                  ),
                                ],
                              ),
                            ),
                            if (connected) const WinIcon(.check),
                            const SizedBox(width: 18),
                          ],
                        ),
                      ),
                      if (expanded)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(45, 4, 18, 16),
                          child: Row(
                            children: [
                              const Expanded(child: Text('示例网络', style: .new(fontSize: 12))),
                              Button(
                                onTap: (_) {
                                  session.device.wlan.connect(connected ? null : name);
                                  setState(() => _network = null);
                                },
                                child: connected ? '断开连接' : '连接',
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        const SizedBox(height: 20),
        _text('网络和 Internet 设置', () => _settings('network'), highlight: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
          child: Text('更改设置，例如将某连接设置为按流量计费。', style: .new(fontSize: 12, color: ink.withValues(alpha: .65))),
        ),
        const Padding(
          padding: EdgeInsets.all(6),
          child: SizedBox(
            height: 66,
            child: WinUniformGrid(
              columns: 3,
              spacing: 4,
              children: [DesktopQuickAction(.wifi), DesktopQuickAction(.flight), DesktopQuickAction(.bluetooth)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _clock() {
    final now = session.localNow;
    final date = _date ?? DateTime(now.year, now.month, now.day);
    final entries = session.calendar.on(date);
    void add() {
      if (_draft.trim().isEmpty) return;
      setState(() {
        session.calendar.save(date: date, title: _draft);
        _creating = false;
        _draft = '';
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 15, 15, 0),
          child: ShellClock(
            seconds: true,
            builder: (time) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                ShellClock.time(time, hour24: prefs.hour24, seconds: true),
                style: .new(fontSize: 42, fontWeight: .w300, lineHeight: 1.25, maxLines: 1),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 7),
          child: _text(ShellClock.longDate(now), () {
            setState(() => _date = DateTime(now.year, now.month, now.day));
          }, highlight: true),
        ),
        const SizedBox(height: 8),
        _line(),
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 8, 13, 12),
          child: Div(
            style: .new(
              vars: {
                Tokens.picker: WinPickerThemeData(
                  today: now,
                  firstWeekday: prefs.firstDayMonday ? DateTime.monday : DateTime.sunday,
                  itemStyle: .new(
                    height: 37,
                    color: ink,
                    onSelected: .new(bgColor: prefs.accent),
                  ),
                ),
              },
            ),
            child: WinCalendar(
              value: date,

              hasEvent: session.calendar.has,
              onChanged: (v) => setState(() {
                _date = v;
                _creating = false;
                _draft = '';
              }),
            ),
          ),
        ),
        _line(),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 13, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateUtilsLocal.same(date, now) ? '今天' : '${date.month}月${date.day}日',
                  style: .new(fontSize: 18, fontWeight: .w600),
                ),
              ),
              WinCommandButton(
                style: const .new(width: 32, height: 32),
                tooltip: '添加事件',
                onPressed: () => setState(() => _creating = !_creating),
                child: WinIcon(_creating ? .close : .add, size: 15),
              ),
            ],
          ),
        ),
        if (_creating)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
            child: Input(
              autofocus: true,
              placeholder: '添加事件或提醒',
              onChanged: (value) => _draft = value,
              onSubmitted: (_) => add(),
              themeData: WinInputThemeData(
                suffix: WinCommandButton(
                  style: const .new(width: 26, height: 22),
                  tooltip: '保存',
                  onPressed: add,
                  child: const WinIcon(.check),
                ),
              ),
            ),
          )
        else if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
            child: Text('没有事件', style: .new(color: ink.withValues(alpha: .7), fontSize: 13)),
          ),
        for (final item in entries) _text(item.summary, () => session.launch(.calendar, page: date.toIso8601String())),
        Padding(
          padding: const EdgeInsets.only(left: 7),
          child: _text('打开日历', () => session.launch(.calendar, page: date.toIso8601String()), highlight: true),
        ),
      ],
    );
  }

  Widget _tray() => Padding(
    padding: const EdgeInsets.all(8),
    child: Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        for (final (app, asset, page, label) in const [
          (DeskApp.settings, 'defender', 'security', 'Windows 安全中心'),
          (DeskApp.settings, 'network', 'network', '网络和 Internet'),
          (DeskApp.tasks, 'taskmanager', null, '任务管理器'),
          (DeskApp.explorer, 'explorer', null, '文件资源管理器'),
          (DeskApp.settings, 'settings', null, '设置'),
          (DeskApp.notepad, 'notepad', null, '记事本'),
        ])
          WinCommandButton(
            style: const .new(width: 39, height: 39),
            tooltip: label,
            onPressed: () => session.launch(app, page: page),
            child: ShellIcon(asset, size: 18),
          ),
      ],
    ),
  );

  Widget _language() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      children: [
        for (final (english, code, title, note) in const [
          (false, '中', '中文(简体，中国)', '微软拼音'),
          (true, '英', '英语(美国)', '美式键盘'),
        ])
          ShellButton(
            selected: prefs.englishInput == english,
            height: 57,
            onPressed: () {
              prefs.update((p) => p.englishInput = english);
              session.dismiss();
            },
            child: Row(
              children: [
                SizedBox(
                  width: 57,
                  child: Center(child: Text(code, style: .new(fontSize: 20))),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(title),
                      Text(note, style: .new(color: ink.withValues(alpha: .64), fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        _text('语言首选项', () => _settings('language'), highlight: true),
      ],
    ),
  );

  Widget _battery() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 16, 10),
    child: Column(
      children: [
        const Row(
          children: [
            WinIcon(.battery, size: 34),
            SizedBox(width: 15),
            Text('86%', style: .new(fontSize: 32, fontWeight: .w300)),
          ],
        ),
        const SizedBox(height: 11),
        Div(
          style: .new(alignment: .centerLeft, width: '100%'),
          child: Text(prefs.saver ? '电源模式：节电模式' : '电源模式：平衡'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const WinIcon(.sun),
            Expanded(
              child: Slider<double>(
                value: prefs.brightness,
                min: 20,
                step: 1,
                valueLabelDisplay: .off,
                style: .new(vars: {Tokens.slider: SliderThemeData(color: link)}),
                onChanged: (v) => prefs.update((p) => p.brightness = v),
              ),
            ),
          ],
        ),
        _text('电源和睡眠设置', () => _settings('power'), highlight: true),
      ],
    ),
  );

  Widget _center() => LayoutBuilder(
    builder: (context, box) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(7, 8, 7, 7),
        child: Column(
          children: [
            _text('管理通知', () => _settings('notifications'), highlight: true),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: session.alerts,
                builder: (context, items, _) {
                  if (items.isEmpty) {
                    return Center(
                      child: Text('没有新通知', style: .new(color: ink.withValues(alpha: .76))),
                    );
                  }
                  return Scroll(
                    children: [
                      _text('清除所有通知', () => session.alerts.value = [], highlight: true),
                      for (final item in items)
                        Div(
                          style: .new(
                            bgColor: ink.withValues(alpha: .1),
                            padding: const EdgeInsets.fromLTRB(13, 10, 6, 14),
                            margin: const .only(bottom: 6),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (item.source != null) ...[item.source!.icon(17), const SizedBox(width: 8)],
                                  Expanded(
                                    child: Text(item.title, style: .new(fontWeight: .w600)),
                                  ),
                                  WinCommandButton(
                                    style: const .new(width: 32, height: 28),
                                    tooltip: '删除通知',
                                    onPressed: () => session.alerts.value = [...items]..remove(item),
                                    child: const WinIcon(.close, size: 12),
                                  ),
                                ],
                              ),
                              Text(item.text),
                              const SizedBox(height: 6),
                              Text(
                                ShellClock.time(item.time),
                                style: .new(fontSize: 11, color: ink.withValues(alpha: .65)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            DesktopQuickActions(
              maxHeight: box.maxHeight - (box.maxHeight >= 275 ? 122 : 88),
              edit: session.initialEditActions,
            ),
            if (box.maxHeight >= 275) ...[
              const SizedBox(height: 7),
              Row(
                children: [
                  const SizedBox(width: 10),
                  const WinIcon(.sun, size: 19),
                  Expanded(
                    child: Slider<double>(
                      value: prefs.brightness,
                      min: 20,
                      step: 1,
                      valueLabelDisplay: .off,
                      style: .new(vars: {Tokens.slider: SliderThemeData(color: link)}),
                      onChanged: (v) => prefs.update((p) => p.brightness = v),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return ThemeModeProvider(
      data: ThemeModeData(brightness: prefs.useDarkShell ? .dark : .light),
      // 通知区域的音量、电源等是系统现代浮层，不沿用经典对话框的尖角滑块。
      child: WinFluent(
        enabled: !(Div.of(context).getVar<bool>(#win7) ?? (Components.instance as WinComponents).win7),
        child: WinFlyoutSurface(
          key: ValueKey('panel-${widget.type.name}'),
          dark: prefs.useDarkShell,
          color: prefs.shellTint,
          translucent: prefs.transparency,
          child: widget.type == .notifications
              ? _center()
              : Scroll(
                  children: [
                    switch (widget.type) {
                      .volume => ListenableBuilder(listenable: session.device, builder: (_, _) => _volume()),
                      .clock => ListenableBuilder(listenable: session.calendar, builder: (_, _) => _clock()),
                      .network => _networks(),
                      .tray => _tray(),
                      .language => _language(),
                      .battery => _battery(),
                      _ => const SizedBox.shrink(),
                    },
                  ],
                ),
        ),
      ),
    );
  }
}

abstract final class DateUtilsLocal {
  static bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}
