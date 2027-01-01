part of 'pages.dart';

/// 添加、断开、移除分别对应不同状态。设备来自会话内的目录，不查询宿主蓝牙或打印机。
extension _Devices on _Page {
  WinSymbol _symbol(Peripheral value) => switch (value) {
    .headset => .headset,
    .mouse => .mouse,
    .keyboard => .keyboard,
    .phone => .phone,
    .display => .projection,
    .printer => .print,
  };

  Future<void> _scan({bool printersOnly = false}) async {
    final choices = [
      for (final value in Peripheral.values)
        if ((value == .printer) == printersOnly && !device.paired.contains(value) && device.canPair(value)) value,
    ];
    final target = await WinDialog.show<Peripheral>(
      context,
      width: 480,
      builder: (dialog) => WinFluent(
        child: WinDialog(
          title: printersOnly ? '添加打印机' : '添加设备',
          actions: [Button(onTap: (_) => Navigator.pop(dialog), child: '取消')],
          child: group([
            if (choices.isEmpty)
              note('未找到其他设备。请检查无线连接，或移除已配对的设备后重试。')
            else ...[
              note('选择要连接的设备。这里只列出虚拟设备，不会扫描附近的真实硬件。'),
              for (final value in choices)
                action(
                  value.nameOnDevice,
                  WinIcon(_symbol(value), size: 26),
                  () => Navigator.pop(dialog, value),
                  subtitle: value.type == .projection || value.type == .printer ? 'WLAN' : '蓝牙 · ${value.category}',
                  id: 'pair-${value.name}',
                ),
            ],
          ]),
        ),
      ),
    );
    if (!mounted || target == null) return;
    if (!device.canPair(target)) return message('无法连接', '无线连接已关闭，请打开后重试。');
    device.pair(target, true);
    local(() => expanded = printersOnly ? target.nameOnDevice : target);
  }

  Future<void> _forget(Peripheral target) async {
    if (!await confirm('删除设备', '确定要删除“${target.nameOnDevice}”吗？需要再次添加才能使用。', accept: '是') || !mounted) return;
    device.pair(target, false);
    local(() => expanded = null);
  }

  Widget _peripheral(Peripheral target) {
    final connected = device.connected(target);
    final title = target.nameOnDevice;
    return item(
      value: target,
      title: title,
      description: connected ? (target == .headset ? '已连接语音、音乐' : '已连接') : '已配对',
      detail: connected && target.type == .input ? '电池 86%' : null,
      icon: WinIcon(_symbol(target), size: 30),
      content: () => [
        if (connected && target == .headset) to(.sound, label: '管理声音设备'),
        if (connected && target == .mouse) to(.mouse, label: '鼠标设置'),
        if (connected && target == .keyboard) to(.typing, label: '输入设置'),
        if (connected && target == .phone) to(.phone, label: '你的手机'),
        if (connected && target == .display) to(.project, label: '投影设置'),
        commands({
          connected ? '断开连接' : '连接': device.canPair(target) ? () => device.connect(target, !connected) : null,
          '删除设备': () => _forget(target),
        }),
      ],
    );
  }

  List<Widget> bluetooth() {
    final devices = device.paired.where((item) => item != .printer);
    return [
      addItem('添加蓝牙或其他设备', () => _scan(), id: 'add-device'),
      toggle('蓝牙', prefs.bluetooth, prefs.setBluetooth, id: 'bluetooth', bottom: 10),
      if (prefs.bluetooth) note('现在可被发现为“${device.name}”。', weak: true) else note('蓝牙已关闭。打开蓝牙以连接到附近的设备。', weak: true),
      for (final category in ['鼠标、键盘和笔', '音频', '无线显示器', '其他设备'])
        if (devices.any((e) => e.category == category)) ...[
          heading(category),
          for (final e in devices.where((d) => d.category == category)) _peripheral(e),
        ],
      heading('更多设备'),
      to(.printers),
      to(.sound),
    ];
  }

  void _printTest(String printer) {
    final page = session.attempt(
      () => files.create(
        files.documents,
        name: files.unique(files.documents, '打印机测试页.txt'),
        kind: .text,
        text:
            'Windows 打印机测试页\r\n\r\n打印机：$printer\r\n计算机：${device.name}\r\n打印时间：${FileStore.formatTime(session.localNow)}',
      ),
    );
    if (page != null) {
      local(() => result = page.name);
      session.notice('已生成测试页', page.path, source: .settings);
    }
  }

  List<Widget> printers() {
    final wireless = Peripheral.printer.nameOnDevice;
    return [
      addItem('添加打印机或扫描仪', prefs.network == null ? null : () => _scan(printersOnly: true), id: 'add-printer'),
      if (prefs.network == null) to(.wifi, label: '连接 WLAN 以查找打印机'),
      heading('打印机和扫描仪'),
      for (final name in device.printers)
        item(
          value: name,
          title: name,
          description: name == wireless && !device.connected(.printer)
              ? '脱机'
              : device.printer == name
              ? '默认值'
              : '就绪',
          icon: const WinIcon(.print, size: 28),
          content: () => [
            note('测试页保存在虚拟文档中，不会启动实际打印。', weak: true),
            commands({
              if (device.printer != name) '设为默认值': () => device.change(() => device.printer = name),
              '打印测试页': name != wireless || device.connected(.printer) ? () => _printTest(name) : null,
              if (name == wireless) '删除设备': () => _forget(.printer),
            }),
          ],
        ),
      if (result != null) ...[
        const SizedBox(height: 16),
        note('已保存：$result', bottom: 5),
        link('打开文档文件夹', () => session.openEntry(files.documents)),
      ],
    ];
  }

  List<Widget> mouse() => [
    heading('打开项目的方式', first: true),
    option('通过单击打开项目', prefs.singleClick, () => change(() => prefs.singleClick = true)),
    option('通过双击打开项目', !prefs.singleClick, () => change(() => prefs.singleClick = false)),
    note('该设置适用于虚拟桌面和文件资源管理器中的项目。', weak: true),
    button('在文件资源管理器中试用', () => session.openEntry(files.computer)),
    heading('指针'),
    toggle('显示虚拟指针定位圈', prefs.largerCursor, (on) => change(() => prefs.largerCursor = on)),
    to(.magnifier),
    to(.cursor),
    if (device.paired.contains(Peripheral.mouse)) ...[heading('蓝牙鼠标'), _peripheral(Peripheral.mouse)],
  ];

  /// 演示输入建议不依赖平台 IME，也不对正在组合的字符做自动替换。
  List<Widget> typing() {
    final words = filter.trim().toLowerCase();
    const vocabulary = {
      'wind': 'Windows',
      'win': 'Windows',
      'blue': 'Bluetooth',
      'hello': 'Hello, Windows!',
      '您好': '您好，欢迎使用 Windows。',
      '桌面': '桌面系统',
      '文件': '文件资源管理器',
    };
    const fixes = {'windwos': 'Windows', 'blutooth': 'Bluetooth', 'widnows': 'Windows', 'keybord': 'keyboard'};
    final fix = fixes[words];
    final suggestions = vocabulary.entries
        .where((e) => e.key.startsWith(words) || e.value.toLowerCase().startsWith(words))
        .map((e) => e.value)
        .toSet();
    return [
      heading('拼写', first: true),
      toggle('突出显示演示词典中的拼写错误', device.spelling, (v) => device.change(() => device.spelling = v)),
      heading('硬件键盘'),
      toggle('在我键入内容时显示文本建议', device.showSuggestions, (v) => device.change(() => device.showSuggestions = v)),
      note('试一试', bottom: 6),
      block(
        Input(
          key: const ValueKey('typing-test'),
          placeholder: '键入 win、windwos 或“文件”',
          value: filter,
          themeData: WinInputThemeData(clearable: true, error: fix != null && device.spelling),
          onChanged: (v) => local(() => filter = v),
        ),
        bottom: 6,
      ),
      if (words.isNotEmpty && device.spelling && fix != null)
        link('你是不是要找：$fix', () => local(() => filter = fix))
      else if (words.isNotEmpty && device.showSuggestions)
        for (final word in suggestions.take(3)) link(word, () => local(() => filter = word), bottom: 4),
      note('示例词典只在上面的输入框中使用，不读取其他输入。', weak: true),
      to(.language),
    ];
  }

  Future<void> _play() async {
    final insert = !files.cardInserted;
    files.insertCard(insert);
    if (!insert || !device.autoPlay || device.onInsert == .ignore) return;
    if (device.onInsert == .ask) {
      final show = await WinDialog.confirm(context, title: '自动播放', message: '检测到相机存储卡。打开文件夹以查看文件？', accept: '打开');
      if (!mounted || !show || !files.cardInserted) return;
    }
    session.openEntry(files.card);
  }

  List<Widget> autoplay() => [
    toggle('为所有媒体和设备使用自动播放', device.autoPlay, (on) => device.change(() => device.autoPlay = on)),
    heading('选择自动播放默认设置'),
    select<MediaAction>(
      '可移动驱动器',
      device.onInsert,
      const {.open: '打开文件夹以查看文件', .ask: '每次都询问我', .ignore: '不执行任何操作'},
      device.autoPlay ? (v) => device.change(() => device.onInsert = v) : null,
      id: 'autoplay-card',
    ),
    heading('相机存储卡'),
    row(const WinIcon(.drive, size: 30), Text(files.cardInserted ? '${files.card.name} · 已连接，只读' : '未插入存储卡')),
    button(files.cardInserted ? '弹出存储卡' : '插入示例存储卡', _play, id: 'insert-card'),
    note('这张卡只包含两张示例图片。可以在“此电脑”中打开和复制，不访问真实设备。', weak: true),
  ];

  Future<void> _linkPhone() async {
    final name = await ask(
      '添加手机',
      '给示例手机命名，不需要手机号码或真实帐户。',
      value: device.mobilePlatform,
      accept: '连接',
      validate: (text) => text.length > 40 ? '设备名称最多 40 个字符。' : null,
    );
    if (!mounted || name == null || !prefs.bluetooth) return;
    device.pair(.phone, true);
    device.change(() => device.linkedPhone = name);
  }

  List<Widget> phone() {
    final name = device.linkedPhone;
    final available = device.connected(.phone);
    return [
      row(
        WinIcon(.phone, size: 48, color: accent),
        group([
          Text(name ?? '将你的手机和电脑关联', style: .new(fontSize: 20, lineHeight: 1.3)),
          Text(
            name == null ? '在电脑上查看来自手机的照片和消息。' : '${device.mobilePlatform} · ${available ? '已连接' : '未连接'}',
            style: .new(color: muted),
          ),
        ]),
      ),
      if (name == null) ...[
        select<String>('你的手机类型', device.mobilePlatform, const {
          'Android': 'Android',
          'iPhone': 'iPhone',
        }, (v) => device.change(() => device.mobilePlatform = v)),
        if (!prefs.bluetooth) button('打开蓝牙', () => prefs.setBluetooth(true)),
        addItem('添加手机', prefs.bluetooth ? _linkPhone : null, id: 'link-phone'),
      ] else ...[
        if (available) ...[
          heading('手机中的照片'),
          block(
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final image
                    in files.pictures.descendants
                        .where((i) => i.kind == .image && Wallpaper.fromFile(i.target) != null)
                        .take(3))
                  WinCommandButton(
                    width: 118,
                    height: 84,
                    semanticLabel: image.name,
                    onPressed: () => session.openEntry(image),
                    child: SizedBox.expand(child: WallpaperPicture.file(image.target, fit: BoxFit.cover)),
                  ),
              ],
            ),
          ),
          button('发送测试通知', () => session.notice(name, '已连接到 ${device.name}。', source: .settings)),
        ] else
          to(.bluetooth, label: '检查蓝牙连接'),
        button('取消关联这部手机', () => _forget(Peripheral.phone)),
      ],
      note('此功能仅模拟设备关联，照片取自虚拟桌面的“图片”文件夹。', weak: true),
      to(.share),
    ];
  }
}
