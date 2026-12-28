part of 'pages.dart';

extension _DisplaySettings on _Page {
  static String _size(Size size) => '${size.width.round()} × ${size.height.round()}';

  /// 更改分辨率与旋转必须确认。超时、关闭或 Esc 都还原，避免窗口变小后无路可退。
  Future<void> _applyDisplay(DisplayMode next) async {
    final previous = prefs.display;
    if (next == previous) return;
    change(() => prefs.display = next);
    final keep = await WinDialog.show<bool>(context, width: 495, builder: (_) => const _DisplayPrompt());
    if (mounted && keep != true && prefs.display == next) change(() => prefs.display = previous);
  }

  List<Widget> display() {
    final mode = prefs.display;
    final sizes = <Size?>[
      null,
      const Size(1920, 1080),
      const Size(1680, 1050),
      const Size(1600, 900),
      const Size(1440, 900),
      const Size(1366, 768),
      const Size(1280, 720),
      const Size(1024, 768),
      const Size(800, 600),
    ];
    final index = sizes.indexOf(mode.resolution);
    return [
      heading('亮度和颜色', first: true),
      slider(
        '更改内置显示器的亮度',
        prefs.brightness,
        (v) => change(() => prefs.brightness = v),
        min: 20,
        id: 'settings-brightness',
        bottom: 18,
      ),
      toggle('夜间模式', prefs.nightLight, (v) => change(() => prefs.nightLight = v), id: 'settings-night', bottom: 6),
      to(.night, bottom: 14),
      heading('Windows HD Color'),
      note('在打开 Windows HD Color 的情况下播放 HDR 视频、玩游戏和使用应用。', bottom: 7),
      to(.hdr),
      heading('缩放与布局'),
      select<double>(
        '更改文本、应用等项目的大小',
        mode.scale,
        {1: '100% (推荐)', 1.25: '125%', 1.5: '150%', 1.75: '175%', 2: '200%', 2.25: '225%', 2.5: '250%'},
        (scale) => change(() => prefs.display = (resolution: mode.resolution, portrait: mode.portrait, scale: scale)),
        id: 'display-scale',
        bottom: 6,
      ),
      to(.text, label: '高级缩放设置', bottom: 17),
      select<int>(
        '显示分辨率',
        index,
        {
          0: '${_size(session.nativeSize)} (推荐)',
          for (var i = 1; i < sizes.length; i++)
            if (sizes[i] != session.nativeSize || i == index) i: _size(sizes[i]!),
        },
        (i) => _applyDisplay((resolution: sizes[i], portrait: mode.portrait, scale: mode.scale)),
        id: 'display-resolution',
      ),
      select<bool>(
        '显示方向',
        mode.portrait,
        const {false: '横向', true: '纵向'},
        (portrait) => _applyDisplay((resolution: mode.resolution, portrait: portrait, scale: mode.scale)),
        id: 'display-orientation',
      ),
      heading('多显示器'),
      note(device.project ? '已连接到客厅显示器' : '选择显示器并更改其设置。更改后可对其进行重新排列。'),
      button('检测', () => local(() => result = device.project ? '已检测到无线显示器。' : '未检测到其他显示器。'), bottom: 8),
      if (result != null) note(result!, weak: true),
      to(.project, label: '连接到无线显示器'),
      to(.advanced),
      link('还原显示设置', prefs.restoreDisplay),
    ];
  }

  List<Widget> night() => [
    note('屏幕发出的蓝光可能使你夜间难以入睡。打开夜间模式，让屏幕显示较暖的颜色。'),
    button(prefs.nightLight ? '立即关闭' : '立即启用', () => change(() => prefs.nightLight = !prefs.nightLight)),
    heading('强度'),
    block(
      SizedBox(
        width: 360,
        child: Row(
          children: [
            const WinIcon(.sun, size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: WinSlider(
                key: const ValueKey('night-strength'),
                value: prefs.nightStrength.toDouble(),
                step: 1,
                onChanged: (v) => change(() => prefs.nightStrength = v.round()),
              ),
            ),
            const SizedBox(width: 14),
            const WinIcon(.moon, size: 21),
          ],
        ),
      ),
    ),
    note(prefs.nightLight ? '夜间模式已打开，正在使用 ${prefs.nightStrength}% 强度。' : '夜间模式已关闭。', weak: true),
    to(.display),
  ];

  List<Widget> hdr() => [
    heading('选择显示器', first: true),
    note('显示器 1: 内部显示器'),
    heading('显示功能'),
    info({'流式传输 HDR 视频': '是', '使用 HDR': '否', '使用 WCG 应用': '否'}),
    toggle('流式传输 HDR 视频', device.hdr, (v) => device.change(() => device.hdr = v)),
    note('预览', emphasis: true),
    block(
      Div(
        style: .new(aspectRatio: 16 / 9, width: '100%'),
        child: Stack(
          fit: .expand,
          children: [
            DesktopWallpaper(preferences: prefs, wallpaper: .dusk),
            if (!device.hdr) const Div(style: .new(bgColor: .new(0x5a595959))),
          ],
        ),
      ),
    ),
    note('这是虚拟显示器上的色彩效果预览，不会更改实际显示器的模式。', weak: true),
  ];

  List<Widget> advanced() {
    final mode = prefs.display;
    final size = mode.resolution ?? session.nativeSize;
    final current = _size(mode.portrait && size.width > size.height ? Size(size.height, size.width) : size);
    return [
      heading('显示器信息', first: true),
      row(
        const WinIcon(.monitor, size: 33),
        group([const Text('显示器 1: 内部显示器', style: .new(fontWeight: .w600)), const Text('连接到 ${VirtualDevice.gpu}')]),
      ),
      info({
        '桌面模式': '$current，${device.refreshRate.toStringAsFixed(2)} Hz',
        '活动信号模式': current,
        '位深度': '8 位',
        '颜色格式': 'RGB',
        '颜色空间': '标准动态范围 (SDR)',
      }),
      to(.hdr),
      heading('刷新率'),
      select<double>('选择刷新率', device.refreshRate, {
        60: '60.000 Hz',
        59.94: '59.940 Hz',
        50: '50.000 Hz',
      }, (hz) => device.change(() => device.refreshRate = hz)),
      note('此选项用于模拟显示器报告的信号模式，不会更改宿主机的刷新率。', weak: true),
    ];
  }
}

/// 使用独立倒计时，既不刷新后面的整个设置窗口，也不重置用户尚未提交的输入。
class _DisplayPrompt extends StatefulWidget {
  const _DisplayPrompt();
  @override
  State<_DisplayPrompt> createState() => _PromptState();
}

class _PromptState extends State<_DisplayPrompt> {
  int remaining = 15;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = 15 - timer.tick;
      if (next <= 0) {
        timer.cancel();
        if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context, false);
      } else {
        setState(() => remaining = next);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WinFluent(
    child: WinDialog(
      title: '是否要保留这些显示设置？',
      actions: [
        WinButton(
          key: const ValueKey('display-keep'),
          primary: true,
          onTap: (_) => Navigator.pop(context, true),
          child: '保留更改',
        ),
        WinButton(
          key: const ValueKey('display-revert'),
          autofocus: true,
          onTap: (_) => Navigator.pop(context, false),
          child: '还原',
        ),
      ],
      child: Text('将在 $remaining 秒后恢复到以前的显示设置。'),
    ),
  );
}
