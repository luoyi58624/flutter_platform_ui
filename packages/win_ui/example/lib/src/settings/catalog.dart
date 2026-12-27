import 'package:win_ui/win_ui.dart';

/// 主页、侧栏和桌面搜索共用一个导航索引。路由标识不依赖本地化标题。
enum SettingGroup {
  system('系统', '显示、声音、通知、电源', .laptop),
  devices('设备', '蓝牙、打印机、鼠标', .devices),
  phone('手机', '连接 Android 设备和 iPhone', .phone),
  internet('网络和 Internet', 'WLAN、飞行模式、VPN', .globe),
  personal('个性化', '背景、锁屏、颜色', .personalize),
  software('应用', '卸载、默认应用、可选功能', .apps),
  user('帐户', '你的帐户、电子邮件、同步设置', .person),
  time('时间和语言', '语音、区域、日期', .timeLanguage),
  gaming('游戏', 'Xbox Game Bar、捕获、游戏模式', .gaming),
  access('轻松使用', '讲述人、放大镜、高对比度', .easeOfAccess),
  search('搜索', '查找我的文件、权限', .search),
  privacy('隐私', '位置、摄像头、麦克风', .lock),
  maintenance('更新和安全', 'Windows 更新、恢复、备份', .sync);

  const SettingGroup(this.title, this.description, this.icon);
  final String title, description;
  final WinSymbol icon;
  List<SettingPage> get pages => SettingPage.values.where((p) => p.group == this && p.parent == null).toList();
  SettingPage get first => pages.first;
}

enum SettingPage {
  display(.system, '屏幕', .monitor, '显示 显示设置 亮度 分辨率 缩放 夜间模式 xianshi display'),
  night(.system, '夜间模式设置', .moon, '暖色 温度 色温 night light', parent: display),
  advanced(.system, '高级显示设置', .monitor, '刷新率 监视器 分辨率 屏幕信息', parent: display),
  hdr(.system, 'Windows HD Color 设置', .brightness, 'HDR 视频 流式传输', parent: display),
  sound(.system, '声音', .volume, '扬声器 音量 静音 麦克风 sound audio'),
  mixer(.system, '应用音量和设备首选项', .sliders, '声音 音量合成器 音频', parent: sound),
  notifications(.system, '通知和操作', .message, '操作中心 消息 弹窗 notifications'),
  focus(.system, '专注助手', .moon, '免打扰 焦点'),
  power(.system, '电源和睡眠', .power, '待机 关机 电池'),
  battery(.system, '电池', .battery, '电量 节电模式'),
  storage(.system, '存储', .drive, '磁盘 空间 文件'),
  tablet(.system, '平板电脑', .tablet, '触摸 触控 平板模式'),
  multitask(.system, '多任务处理', .taskView, '窗口 贴靠 对齐'),
  project(.system, '投影到此电脑', .projection, '无线显示器 连接 投屏'),
  share(.system, '体验共享', .share, '附近共享 跨设备'),
  clipboard(.system, '剪贴板', .paste, '剪切板 粘贴 复制'),
  remote(.system, '远程桌面', .remote, '远程访问 远程连接'),
  about(.system, '关于', .info, '设备规格 计算机 版本 系统信息 about'),
  bluetooth(.devices, '蓝牙和其他设备', .bluetooth, '蓝牙 设备 bluetooth'),
  printers(.devices, '打印机和扫描仪', .print, '打印 PDF'),
  mouse(.devices, '鼠标', .mouse, '单击 双击 指针 wheel'),
  typing(.devices, '输入', .keyboard, '键盘 语言 文字建议'),
  autoplay(.devices, '自动播放', .play, '可移动驱动器 内存卡 自动打开'),
  phone(.phone, '你的手机', .phone, '移动 连接 phone'),
  network(.internet, '状态', .globe, '网络连接 Internet IP'),
  wifi(.internet, 'WLAN', .wifi, '无线网络 wifi wi-fi'),
  flight(.internet, '飞行模式', .airplane, '离线 无线'),
  vpn(.internet, 'VPN', .shield, '虚拟专用网络 代理'),
  networkUsage(.internet, '数据使用量', .graph, '流量 使用情况', parent: network),
  wifiDetails(.internet, '硬件属性', .info, 'IP 地址 无线网卡', parent: wifi),
  background(.personal, '背景', .picture, '壁纸 桌面 图片 纯色 设置 background'),
  colors(.personal, '颜色', .palette, '深色 浅色 主题 强调色 透明 标题栏 任务栏 dark theme color'),
  lock(.personal, '锁屏界面', .lock, '锁定 屏保'),
  themes(.personal, '主题', .monitor, '桌面图标 Windows 7 Aero theme'),
  icons(.personal, '桌面图标设置', .desktop, '此电脑 计算机 回收站 用户文件 网络', parent: themes),
  start(.personal, '开始', .windows, '开始菜单 磁贴 应用列表 start'),
  taskbar(.personal, '任务栏', .taskView, '系统托盘 任务视图 通知区域 taskbar'),
  tray(.personal, '打开或关闭系统图标', .volume, '任务栏 托盘 时钟 音量 网络', parent: taskbar),
  apps(.software, '应用和功能', .tiles, '程序 已安装 应用管理'),
  features(.software, '可选功能', .apps, '卸载 安装 附件', parent: apps),
  defaults(.software, '默认应用', .document, '文件关联 打开方式'),
  startup(.software, '启动', .power, '启动项 自启动 开机'),
  account(.user, '帐户信息', .person, '你的信息 用户 头像 名称 账户'),
  signin(.user, '登录选项', .lock, '锁定 登录'),
  date(.time, '日期和时间', .clock, '时间 时区 日历 时钟 格式'),
  region(.time, '区域', .globe, '日期格式 周起始日'),
  language(.time, '语言', .language, '键盘 输入法 简体中文'),
  gamebar(.gaming, 'Xbox Game Bar', .gamepad, '录制 快捷方式 游戏栏'),
  captures(.gaming, '捕获', .camera, '截图 屏幕截图 录制'),
  game(.gaming, '游戏模式', .gamepad, '游戏 性能'),
  text(.access, '显示', .monitor, '放大 文字 字体 大小 动画'),
  cursor(.access, '文本光标', .rename, '插入符 编辑'),
  magnifier(.access, '放大镜', .zoomIn, '放大 缩放 辅助'),
  contrast(.access, '高对比度', .eye, '辅助功能 无障碍 颜色'),
  narrator(.access, '讲述人', .person, '朗读 屏幕阅读器 无障碍'),
  permissions(.search, '权限和历史记录', .search, '搜索 历史记录 最近访问'),
  indexing(.search, '搜索 Windows', .folder, '索引 文档 文件'),
  privacy(.privacy, '常规', .lock, '应用权限 隐私'),
  location(.privacy, '位置', .globe, '定位'),
  camera(.privacy, '相机', .camera, '摄像头'),
  microphone(.privacy, '麦克风', .microphone, '录音 输入 麦克风访问权限'),
  update(.maintenance, 'Windows 更新', .update, '检查更新 补丁'),
  security(.maintenance, 'Windows 安全中心', .shield, '安全 防护'),
  backup(.maintenance, '备份', .drive, '文件历史 还原'),
  recovery(.maintenance, '恢复', .undo, '重置此电脑 还原 初始化');

  const SettingPage(this.group, this.title, this.icon, this.keywords, {this.parent});

  /// 二级详情页沿用上级导航的选中标记，搜索和深链接仍能直达。
  final SettingPage? parent;
  final SettingGroup group;
  final String title, keywords;
  final WinSymbol icon;

  static SettingPage? byId(String? id) => switch (id?.toLowerCase()) {
    'personalization' => background,
    'windowsupdate' => update,
    'powersleep' => power,
    'network-status' => network,
    'network-wifi' => wifi,
    'personalization-start' => start,
    'appsfeatures' => apps,
    'yourinfo' => account,
    'dateandtime' => date,
    'easeofaccess-display' => text,
    final key? => values.where((p) => p.name.toLowerCase() == key).firstOrNull,
    null => null,
  };

  static List<SettingPage> search(String query) {
    final word = query.trim().toLowerCase();
    if (word.isEmpty) return [];
    // Windows 中这些检索词既出现在二级页标题中，又指向常用的一级控制。
    // 打开“音量”应先看到主音量，而非某个应用的混音器。
    final direct = switch (word) {
      '音量' || '主音量' || '扬声器' => sound,
      '显示' || '分辨率' || '亮度' || '缩放' => display,
      '字体' || '文字大小' => text,
      '系统' => display,
      '时区' || '时间' => date,
      '蓝牙' => bluetooth,
      '壁纸' || '桌面背景' => background,
      '网络' => network,
      _ => null,
    };
    int rank(SettingPage p) {
      if (p == direct) return -1;
      if (p.title.toLowerCase() == word) return 0;
      if (p.title.toLowerCase().contains(word)) return 1;
      if (p.keywords.toLowerCase().contains(word) || p.name.toLowerCase().contains(word)) return 2;
      if (p.group.title.toLowerCase().contains(word)) return 3;
      return 4;
    }

    final matches = values.where((p) => rank(p) < 4).toList();
    matches.sort((a, b) {
      final score = rank(a).compareTo(rank(b));
      return score != 0 ? score : a.index.compareTo(b.index);
    });
    return matches;
  }
}
