import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/catalog.dart';

/// 仅用于本示例的进程和设备。系统进程与服务目录不查询宿主电脑。
enum TaskPage {
  processes('进程'),
  performance('性能'),
  history('应用历史记录'),
  startup('启动'),
  users('用户'),
  details('详细信息'),
  services('服务');

  const TaskPage(this.title);
  final String title;
}

enum Rate {
  high('高(H)', 500),
  normal('正常(N)', 1000),
  low('低(L)', 4000),
  paused('已暂停(P)', 0);

  const Rate(this.label, this.milliseconds);
  final String label;
  final int milliseconds;
}

enum Resource {
  cpu('CPU', 0xff117dbb),
  memory('内存', 0xff8b12ae),
  systemDisk('磁盘 0 (C:)', 0xff4f9918),
  dataDisk('磁盘 1 (D:)', 0xff4f9918),
  network('WLAN', 0xffa34b00),
  gpu('GPU 0', 0xff5c60ba);

  const Resource(this.label, this.color);
  final String label;
  final int color;
  Color ink(bool dark) => dark ? Color.lerp(Color(color), const Color(0xffffffff), .51)! : Color(color);
  bool get drive => this == systemDisk || this == dataDisk;
}

enum TaskGroup {
  apps('应用'),
  background('后台进程'),
  windows('Windows 进程');

  const TaskGroup(this.label);
  final String label;
}

/// 可以在“服务”和“详细信息”之间按同一 PID 跳转。只允许停止可选服务。
enum TaskService {
  audio('Audiosrv', 936, 'Windows 音频', 'LocalServiceNetworkRestricted'),
  network('Dhcp', 968, 'DHCP Client', 'LocalServiceNetworkRestricted', locked: true),
  event('EventLog', 880, 'Windows 事件日志', 'LocalServiceNetworkRestricted', locked: true),
  font('FontCache', 1168, 'Windows 字体缓存服务', 'LocalService'),
  finder('WSearch', 3440, 'Windows Search', 'SearchIndexer'),
  spooler('Spooler', 2272, 'Print Spooler', 'spoolsv'),
  theme('Themes', 1152, '主题', 'netsvcs'),
  time('W32Time', null, 'Windows Time', 'LocalService'),
  update('wuauserv', null, 'Windows 更新', 'netsvcs'),
  diagnostics('DPS', 1232, '诊断策略服务', 'LocalServiceNoNetwork'),
  devices('DeviceAssociationService', 1688, '设备关联服务', 'LocalSystemNetworkRestricted'),
  tasks('Schedule', 832, '任务计划程序', 'netsvcs', locked: true),
  background('BITS', null, '后台智能传输服务', 'netsvcs'),
  transfer('BthAvctpSvc', null, 'AVCTP 服务', 'LocalService'),
  bluetooth('bthserv', null, '蓝牙支持服务', 'LocalService'),
  vpn('RasMan', null, '远程访问连接管理器', 'netsvcs'),
  host('Winmgmt', 1072, 'Windows Management Instrumentation', 'netsvcs', locked: true),
  store('InstallService', null, 'Microsoft Store 安装服务', 'netsvcs'),
  notification('WpnService', 2172, 'Windows 推送通知系统服务', 'netsvcs'),
  location('lfsvc', null, '地理定位服务', 'netsvcs'),
  keyboard('TabletInputService', 1436, '触摸键盘和手写面板服务', 'LocalSystemNetworkRestricted');

  const TaskService(this.code, this.initialPid, this.title, this.group, {this.locked = false});
  final String code, title, group;
  final int? initialPid;
  final bool locked;
  String get executable => switch (this) {
    finder => 'SearchIndexer.exe',
    spooler => 'spoolsv.exe',
    _ => 'svchost.exe',
  };
  String get display => switch (this) {
    finder => 'Microsoft Windows Search 索引器',
    spooler => '后台处理程序子系统应用',
    _ => '服务主机: $title',
  };

  String get command => switch (this) {
    finder => r'C:\Windows\system32\SearchIndexer.exe /Embedding',
    spooler => r'C:\Windows\System32\spoolsv.exe',
    _ => 'C:\\Windows\\system32\\svchost.exe -k $group -p',
  };
  String get account => group.startsWith('LocalService') ? '本地服务' : '本地系统';
  String get description => switch (this) {
    audio => '管理基于 Windows 的程序使用的音频设备和声音效果。',
    network => '为网络适配器分配 IP 地址并更新 DNS 记录。',
    event => '记录和查询来自系统与应用程序的事件。',
    font => '缓存常用字体数据，提高字体加载速度。',
    finder => '为文件和内容建立索引，提供快速搜索结果。',
    spooler => '将打印文档加载到内存中以便稍后打印。可在此处停止或重新启动打印后台处理服务。',
    theme => '管理窗口、控件和桌面使用的视觉样式。',
    time => '在网络上维护日期和时间同步。',
    update => '检测、下载和安装 Windows 及其他程序的更新。',
    diagnostics => '检测系统组件的问题并提供诊断信息。',
    devices => '支持在系统和有线或无线设备之间进行配对。',
    tasks => '按指定时间或条件运行计划任务。',
    background => '利用空闲的网络带宽在后台传送文件。',
    transfer => '支持蓝牙音频和视频控制传输。',
    bluetooth => '发现、关联并管理远程蓝牙设备。',
    vpn => '管理远程访问和虚拟专用网络连接。',
    host => '为系统和应用程序提供管理信息。',
    store => '按需处理 Microsoft Store 应用的安装请求。',
    notification => '提供应用和系统通知所需的本地服务。',
    location => '在获得授权时向应用提供位置服务。',
    keyboard => '启用触摸键盘和手写面板功能。',
  };
}

/// 每项资源占用采用任务管理器的显示单位：百分比、MB、MB/s、Mbps、百分比。
class const Usage({
  final double cpu = 0,
  final double memory = 0,
  final double disk = 0,
  final double network = 0,
  final double gpu = 0,
}) {
  Usage operator +(Usage other) => Usage(
    cpu: cpu + other.cpu,
    memory: memory + other.memory,
    disk: disk + other.disk,
    network: network + other.network,
    gpu: gpu + other.gpu,
  );

  double get energy => cpu + disk * 2 + gpu * .7;
  String get power => switch (energy) {
    > 30 => '非常高',
    > 15 => '高',
    > 8 => '中',
    > 2 => '低',
    _ => '非常低',
  };
}

/// 会话任务与仿真后台任务的共同只读快照。仅真实应用实例携带当前桌面的窗口句柄。
class const ProcessInfo({
  required final int pid,
  required final String name,
  required final String executable,
  required final TaskGroup group,
  required final String icon,
  required final Usage usage,
  final DeskApp? app,
  final WinWindow? window,
  final TaskService? service,
  final bool locked = false,
  final bool suspended = false,
}) {
  String get status => suspended ? '已挂起' : '正在运行';
  String get title => window?.title ?? name;
  int get threads => 8 + pid % 37;
  int get handles => 275 + pid % 1650;
  bool get user => group == .apps || group == .background && !locked;
}

class const _Worker(
  final int pid,
  final String name,
  final String executable,
  final String icon,
  final double memory, {
  final double weight = .3,
  final bool protected = false,
  final bool paused = false,
});

/// 使用互不重叠的固定编号，便于在进程、服务及详情视图间切换。
abstract final class WorkerCatalog {
  static const background = [
    _Worker(2408, 'Antimalware Service Executable', 'MsMpEng.exe', 'defender', 168.5, weight: 1.6, protected: true),
    _Worker(2044, 'Application Frame Host', 'ApplicationFrameHost.exe', 'document', 18.4),
    _Worker(1628, 'COM Surrogate', 'dllhost.exe', 'document', 7.1),
    _Worker(3692, 'Cortana', 'Cortana.exe', 'settings', 12.4, paused: true),
    _Worker(2660, 'CTF 加载程序', 'ctfmon.exe', 'control_panel', 5.8),
    _Worker(3844, 'Microsoft OneDrive', 'OneDrive.exe', 'network', 79.3, weight: 1.7),
    _Worker(2780, 'Microsoft Store', 'WinStore.App.exe', 'store', 3.4, paused: true),
    _Worker(3712, 'Microsoft Windows Search 筛选器主机', 'SearchFilterHost.exe', 'document', 6.0),
    _Worker(2392, 'Runtime Broker', 'RuntimeBroker.exe', 'document', 9.3),
    _Worker(3276, 'Runtime Broker', 'RuntimeBroker.exe', 'document', 4.3),
    _Worker(3764, 'Runtime Broker', 'RuntimeBroker.exe', 'document', 7.9),
    _Worker(3500, 'Windows 安全中心通知图标', 'SecurityHealthSystray.exe', 'defender', 2.5),
    _Worker(2224, 'Windows 安全中心服务', 'SecurityHealthService.exe', 'defender', 6.9, protected: true),
    _Worker(2724, 'Windows Shell 体验主机', 'ShellExperienceHost.exe', 'computer', 30.8, weight: .6, protected: true),
    _Worker(3428, 'Windows 音频设备图形隔离', 'audiodg.exe', 'music', 9.4),
    _Worker(3380, '开始', 'StartMenuExperienceHost.exe', 'computer', 24.1, protected: true),
    _Worker(3568, '搜索', 'SearchApp.exe', 'explorer', 94.2, weight: .5),
    _Worker(3884, '手机连接', 'YourPhone.exe', 'photos', 3.6, paused: true),
    _Worker(3980, '邮件', 'HxOutlook.exe', 'mail', 17.2, paused: true),
  ];
  static const windows = [
    _Worker(4, 'System', 'System', 'computer', .1, weight: 2.5),
    _Worker(116, '注册表', 'Registry', 'document', 68),
    _Worker(596, 'Windows 会话管理器', 'smss.exe', 'document', 1.1),
    _Worker(704, '客户端服务器运行时进程', 'csrss.exe', 'document', 4.3),
    _Worker(736, 'Windows 启动应用程序', 'wininit.exe', 'document', 2.3),
    _Worker(804, '本地安全机构进程', 'lsass.exe', 'defender', 28.4),
    _Worker(860, '服务和控制器应用', 'services.exe', 'control_panel', 7.6),
    _Worker(1004, 'Windows 登录应用程序', 'winlogon.exe', 'document', 2.4),
    _Worker(1060, '桌面窗口管理器', 'dwm.exe', 'computer', 114, weight: 2.9),
    _Worker(2116, 'Windows 资源管理器', 'explorer.exe', 'explorer', 97.9, weight: 1.6),
    _Worker(3900, '系统中断', 'Interrupts', 'computer', 0),
  ];
}
