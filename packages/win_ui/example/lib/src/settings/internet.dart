part of 'pages.dart';

extension _Internet on _Page {
  Widget _connection() {
    final wlan = device.wlan;
    final connected = wlan.online;
    final color = connected ? accent : muted;
    return block(
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 18),
            child: Row(
              children: [
                WinIcon(.laptop, size: 38, color: color),
                Expanded(
                  child: Div(
                    style: .new(height: 1, bgColor: color, width: '100%'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: WinIcon(prefs.airplane ? .airplane : .wifi, size: 34, color: color),
                ),
                Expanded(
                  child: Div(
                    style: .new(height: 1, bgColor: color, width: '100%'),
                  ),
                ),
                if (!connected) ...[
                  WinIcon(.close, size: 17, color: color),
                  Expanded(
                    child: Div(
                      style: .new(height: 1, bgColor: color, width: '100%'),
                    ),
                  ),
                ],
                WinIcon(.globe, size: 38, color: color),
              ],
            ),
          ),
          Text(wlan.name ?? '未连接', style: .new(fontSize: 16)),
          if (wlan.profile case final profile?) Text(profile.private ? '专用网络' : '公用网络', style: .new(color: muted)),
        ],
      ),
    );
  }

  List<Widget> network() {
    final wlan = device.wlan;
    return [
      heading('网络状态', first: true),
      _connection(),
      if (wlan.online) ...[
        note('你已连接到 Internet', emphasis: true, bottom: 6),
        note('如果你拥有流量受限的套餐，可以将此网络设为按流量计费的连接。', weak: true),
        if (wlan.tunnel case final name?) link('VPN: $name · 已连接', () => open(.vpn), icon: .shield),
        block(
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              button('属性', () => open(.wifiDetails), bottom: 0),
              button('数据使用量', () => open(.networkUsage), bottom: 0),
            ],
          ),
        ),
      ] else ...[
        note(
          prefs.airplane
              ? '飞行模式已打开'
              : !prefs.wifi
              ? 'WLAN 已关闭'
              : '未连接到任何网络',
          emphasis: true,
        ),
        if (!prefs.wifi) button('打开 WLAN', () => prefs.setWifi(true)),
      ],
      link('显示可用网络', () => session.show(.network), icon: .wifi),
      heading('高级网络设置'),
      to(.wifiDetails, label: '查看硬件和连接属性'),
      to(.vpn, label: '设置 VPN 连接'),
      link('查看网络性能', () => session.launch(.tasks, page: 'network'), icon: .graph),
      button('网络重置', _resetNetwork),
      note('网络和流量仅为虚拟桌面的演示数据，不会建立实际连接。', weak: true),
    ];
  }

  Future<void> _resetNetwork() async {
    if (!await confirm('网络重置', '这将断开当前连接并移除本会话中的 VPN 配置，保留数据使用记录。', accept: '重置') || !mounted) return;
    final wlan = device.wlan;
    for (final profile in wlan.connections) {
      wlan.remove(profile);
    }
    wlan.connect(null);
    prefs.setWifi(true);
  }

  List<Widget> wifi() {
    final wlan = device.wlan;
    return [
      toggle('WLAN', prefs.wifi, prefs.setWifi, id: 'wifi'),
      if (prefs.wifi) ...[
        if (wlan.online)
          action(
            wlan.name!,
            const WinIcon(.wifi, size: 26),
            () => open(.wifiDetails),
            subtitle: wlan.profile?.metered == true ? '已连接，按流量计费' : '已连接，安全',
            trailing: const WinIcon(.right, size: 12),
            id: 'wifi-profile',
          ),
        const SizedBox(height: 12),
        link('显示可用网络', () => session.show(.network)),
        to(.wifiDetails),
        heading('管理已知网络'),
        for (final name in DesktopPreferences.networks)
          item(
            value: 'ssid-$name',
            title: name,
            description: wlan.name == name ? '已连接，安全' : '安全',
            icon: const WinIcon(.wifi, size: 22),
            content: () => [
              commands({
                if (wlan.name == name) '属性': () => open(.wifiDetails),
                wlan.name == name ? '断开连接' : '连接': () {
                  wlan.connect(wlan.name == name ? null : name);
                  local(() => expanded = null);
                },
              }),
            ],
          ),
      ] else
        note('打开 WLAN，以查看和连接到可用的网络。', weak: true),
      heading('相关选项'),
      to(.flight),
      to(.networkUsage),
    ];
  }

  List<Widget> wifiDetails() {
    final wlan = device.wlan;
    final p = wlan.profile;
    return [
      if (p == null) ...[
        note('WLAN 未连接。'),
        to(.wifi, label: '连接到无线网络'),
      ] else ...[
        heading('网络配置文件', first: true),
        option('公用', !p.private, () => wlan.configure(private: false), subtitle: '在公共场所使用。其他设备无法通过此网络发现你的电脑。'),
        option('专用', p.private, () => wlan.configure(private: true), subtitle: '在受信任的家庭或工作网络中使用，允许发现设备。'),
        heading('按流量计费的连接'),
        toggle('设为按流量计费的连接', p.metered, (v) => wlan.configure(metered: v), id: 'metered'),
        to(.networkUsage, label: '查看数据使用情况'),
      ],
      heading('属性'),
      info({
        'SSID': wlan.name ?? '未连接',
        '协议': 'Wi-Fi 5 (${VirtualDevice.protocol})',
        '安全类型': 'WPA2 - 个人',
        '网络频带': '5 GHz',
        '链接速度': p == null ? '—' : '${VirtualDevice.linkSpeed.toInt()}/${VirtualDevice.linkSpeed.toInt()} (Mbps)',
        'IPv4 地址': p == null ? '—' : VirtualDevice.ip,
        'IPv6 地址': p == null ? '—' : VirtualDevice.ip6,
        '制造商': 'Intel Corporation',
        '描述': VirtualDevice.wifi,
        '驱动程序版本': '22.250.1.2',
      }),
    ];
  }

  List<Widget> flight() => [
    toggle('打开此设置以停止所有无线通信，例如 WLAN 和蓝牙。', prefs.airplane, prefs.setAirplane, id: 'airplane'),
    heading('无线设备'),
    toggle('WLAN', prefs.wifi, prefs.setWifi, id: 'flight-wifi'),
    toggle('蓝牙', prefs.bluetooth, prefs.setBluetooth, id: 'flight-bluetooth'),
    to(.wifi, label: '选择可用的网络'),
    to(.bluetooth),
  ];

  Future<void> _addVpn() async {
    final wlan = device.wlan;
    final value = await ask('添加 VPN 连接', '连接名称（仅在演示中使用，不需要服务器、帐号或密码）', validate: wlan.validate);
    if (!mounted || value == null || !wlan.add(value)) return;
    local(() => expanded = 'vpn-$value');
  }

  Future<void> _removeVpn(String name) async {
    if (!await confirm('删除 VPN 连接', '确定要删除“$name”吗？', accept: '删除') || !mounted) return;
    device.wlan.remove(name);
    local(() => expanded = null);
  }

  List<Widget> vpn() {
    final wlan = device.wlan;
    return [
      addItem('添加 VPN 连接', _addVpn, id: 'add-vpn'),
      if (!wlan.online) to(.wifi, label: '连接 WLAN 后才能使用 VPN'),
      for (final name in wlan.connections)
        item(
          value: 'vpn-$name',
          title: name,
          description: wlan.tunnel == name ? '已连接' : '未连接',
          icon: const WinIcon(.shield, size: 28),
          content: () => [
            commands({
              wlan.tunnel == name ? '断开连接' : '连接': !wlan.online
                  ? null
                  : () => wlan.switchTunnel(wlan.tunnel == name ? null : name),
              '删除': () => _removeVpn(name),
            }),
          ],
        ),
      heading('连接状态'),
      note(wlan.tunnel == null ? '当前没有活动的 VPN 连接。' : '已连接到 ${wlan.tunnel}。'),
      note('只模拟连接状态。不会改变宿主网络，也不提供加密或流量转发。', weak: true),
    ];
  }

  List<Widget> networkUsage() {
    final wlan = device.wlan;
    final entries = [for (final app in DeskApp.values) (app, wlan.usage(app))]
      ..sort((a, b) => b.$2.bytes.compareTo(a.$2.bytes));
    final total = entries.fold<int>(0, (old, pair) => old + pair.$2.bytes);
    final cost = entries.fold<int>(0, (old, pair) => old + pair.$2.metered);
    return [
      heading('用量统计信息', first: true),
      if (!prefs.trackUsage) ...[note('已关闭应用使用历史记录。'), to(.privacy, label: '管理使用历史记录')],
      note('WLAN  ·  ${FileStore.formatBytes(total)}', emphasis: true, bottom: 6),
      note('按流量计费：${FileStore.formatBytes(cost)}', weak: true),
      block(
        Progress(
          max: 1,
          value: total == 0 ? 0 : cost / total,
          color: accent,
          style: .new(height: 6, border: .all(borderWidth: 0)),
        ),
      ),
      note('统计起点：${FileStore.formatTime(prefs.localTime(wlan.resetAt ?? session.started))}', weak: true),
      for (final (app, data) in entries)
        if (data.bytes > 0)
          row(
            app.icon(28),
            group([Text(app.title), Text(FileStore.formatBytes(data.bytes), style: .new(color: muted))]),
          ),
      if (total == 0) note('没有可用的使用记录。', weak: true),
      button(
        '重置使用情况统计信息',
        total == 0
            ? null
            : () async {
                if (await confirm('重置使用情况统计信息', '将清除本次会话的所有网络用量记录。', accept: '重置') && mounted) wlan.reset();
              },
      ),
      link('打开任务管理器', () => session.launch(.tasks, page: 'history')),
    ];
  }
}
