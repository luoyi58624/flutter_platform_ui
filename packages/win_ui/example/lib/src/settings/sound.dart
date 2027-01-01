part of 'pages.dart';

extension _AudioSettings on _Page {
  Widget _volume() {
    final off = prefs.volume == 0 || prefs.muted;
    return block(
      SizedBox(
        width: 360,
        child: Row(
          children: [
            WinCommandButton(
              tooltip: off ? '取消静音' : '静音',
              key: const ValueKey('master-mute'),
              style: const .new(width: 32, height: 32),
              onPressed: () => change(() {
                prefs.muted = !off;
                if (prefs.volume == 0) prefs.volume = 30;
              }),
              child: WinIcon(off ? .mute : .volume, size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Slider<double>(
                key: const ValueKey('master-volume'),
                value: prefs.volume,
                step: 1,
                valueLabelDisplay: .off,
                onChanged: (v) => change(() {
                  prefs.volume = v;
                  prefs.muted = v == 0;
                }),
              ),
            ),
            SizedBox(
              width: 56,
              child: Text('${prefs.volume.round()}', style: .new(fontSize: 18, textAlign: .center)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> sound() {
    final mic = device.accepts(.microphone, .settings);
    return [
      heading('输出', first: true),
      select<String>(
        '选择输出设备',
        device.activeOutput,
        {for (final item in device.outputs) item: item},
        (item) => device.change(() => device.output = item),
        width: 340,
        bottom: 9,
      ),
      note('应用可能有自己的音频设置。某些应用可能使用与此处所选设备不同的设备。', weak: true, bottom: 5),
      link('设备属性', () => expand('speaker')),
      if (expanded == 'speaker') ...[
        note(device.activeOutput, emphasis: true),
        toggle('单声道音频', device.mono, (value) => device.change(() => device.mono = value)),
      ],
      note('主音量', bottom: 4),
      _volume(),
      button(
        '疑难解答',
        () => message(
          '正在播放音频',
          prefs.volume == 0 || prefs.muted ? '扬声器已静音。请使用音量旁边的按钮取消静音。' : '${device.activeOutput} 工作正常。',
        ),
      ),
      to(.bluetooth, label: '管理声音设备'),
      heading('输入'),
      select<String>(
        '选择输入设备',
        device.activeInput,
        {for (final item in device.inputs) item: item},
        (item) => device.change(() => device.input = item),
        width: 340,
        bottom: 8,
      ),
      link('输入设备属性', () => expand('microphone')),
      if (expanded == 'microphone')
        slider('麦克风音量', device.micLevel, mic ? (v) => device.change(() => device.micLevel = v.round()) : null),
      note('测试麦克风', bottom: 8),
      _MicTest(level: mic ? device.micLevel : 0),
      to(.microphone, label: mic ? '麦克风隐私设置' : '麦克风访问已关闭'),
      heading('高级声音选项'),
      to(.mixer),
    ];
  }

  List<Widget> mixer() => [
    note('主音量', bottom: 5),
    _volume(),
    heading('应用'),
    note('为正在运行的应用选择不同的音量。', weak: true),
    ListenableBuilder(
      listenable: session.windows,
      builder: (context, _) => group([
        for (final app in session.instances.map((i) => i.app).toSet())
          row(
            app.icon(32),
            group([
              Text(app.title),
              Row(
                children: [
                  Expanded(
                    child: Slider<double>(
                      value: device.volumes[app] ?? 100,
                      step: 1,
                      valueLabelDisplay: .off,
                      onChanged: (v) => device.change(() => device.volumes[app] = v),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text('${(device.volumes[app] ?? 100).round()}', style: .new(textAlign: .center)),
                  ),
                ],
              ),
            ]),
          ),
      ]),
    ),
    divider(),
    button('重置', () => device.change(device.volumes.clear)),
  ];

  List<Widget> notifications() {
    final on = prefs.notifications;
    return [
      heading('快速操作', first: true),
      link('编辑快速操作', () => session.show(.notifications, editActions: true)),
      heading('通知'),
      toggle('获取来自应用和其他发送者的通知', on, (v) {
        change(() => prefs.notifications = v);
        if (!v) session.toast.value = null;
      }, id: 'all-notifications'),
      check(
        '显示通知横幅',
        prefs.banners,
        on
            ? (v) {
                change(() => prefs.banners = v);
                if (!v) session.toast.value = null;
              }
            : null,
      ),
      check('在操作中心图标上显示新通知数量', prefs.showMessageCount, on ? (v) => change(() => prefs.showMessageCount = v) : null),
      select<int>('通知显示时间', prefs.bannerSeconds, const {
        5: '5 秒',
        7: '7 秒',
        15: '15 秒',
        30: '30 秒',
        60: '1 分钟',
      }, on && prefs.banners ? (v) => change(() => prefs.bannerSeconds = v) : null),
      to(.focus, label: '专注助手设置'),
      button(
        '发送测试通知',
        on ? () => session.notice('设置', '你可以在操作中心查看这条通知。', source: .settings) : null,
        id: 'test-notification',
      ),
      heading('获取来自这些发送者的通知'),
      for (final app in DeskApp.values.where((a) => a.shownInStart && prefs.installed(a)))
        block(
          Row(
            children: [
              app.icon(26),
              const SizedBox(width: 14),
              Expanded(child: Text(app.title)),
              const SizedBox(width: 8),
              Div(
                semantics: .new(label: app.title),
                child: Switch(
                  key: ValueKey('notify-${app.name}'),
                  disabled: !on,
                  value: !prefs.disabledNotifications.contains(app),
                  label: prefs.disabledNotifications.contains(app) ? '关' : '开',
                  onChanged: (v) =>
                      change(() => v ? prefs.disabledNotifications.remove(app) : prefs.disabledNotifications.add(app)),
                ),
              ),
            ],
          ),
          top: 8,
          bottom: 12,
        ),
    ];
  }

  List<Widget> focus() => [
    note('选择要查看和收听的通知。其他通知将直接进入操作中心，你可随时查看。', bottom: 22),
    for (final (policy, title, description) in const [
      (FocusPolicy.off, '关闭', '获取来自应用和联系人的所有通知。'),
      (FocusPolicy.priority, '仅优先通知', '只显示优先级列表中所选应用的通知。'),
      (FocusPolicy.alarms, '仅闹钟', '隐藏应用的通知横幅。'),
    ])
      option(title, prefs.focusPolicy == policy, () => change(() => prefs.focusPolicy = policy), subtitle: description),
    link('自定义优先级列表', () => expand('priority')),
    if (expanded == 'priority') ...[
      heading('应用'),
      for (final app in DeskApp.values.where((a) => a.shownInStart && prefs.installed(a)))
        check(
          app.title,
          prefs.priorityApps.contains(app),
          (v) => change(() => v ? prefs.priorityApps.add(app) : prefs.priorityApps.remove(app)),
        ),
    ],
    to(.notifications, label: '通知和操作设置'),
    link('在操作中心查看通知', () => session.show(.notifications)),
  ];
}

/// 音频检查使用有限的演示脉冲，不申请或读取麦克风。
class const _MicTest({required final int level}) extends StatefulWidget {
  @override
  State<_MicTest> createState() => _MicTestState();
}

class _MicTestState extends State<_MicTest> {
  Timer? pulse;
  double amplitude = 0;
  void _start() {
    if (!DesktopSession.of(context).device.requestSample(.microphone, .settings)) return;
    pulse?.cancel();
    pulse = Timer.periodic(const Duration(milliseconds: 90), (timer) {
      if (!mounted || timer.tick >= 21 || widget.level == 0) {
        timer.cancel();
        if (mounted) setState(() => amplitude = 0);
      } else {
        setState(() => amplitude = (.13 + .85 * math.sin(timer.tick * 1.1).abs()) * widget.level / 100);
      }
    });
  }

  @override
  void dispose() {
    pulse?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 330,
          child: Progress(
            max: 1,
            value: widget.level == 0 ? 0 : amplitude,
            style: .new(height: 8, border: .all(borderWidth: 0)),
          ),
        ),
        const SizedBox(height: 12),
        Button(disabled: widget.level == 0, onTap: (_) => _start(), child: '测试示例信号'),
      ],
    ),
  );
}
