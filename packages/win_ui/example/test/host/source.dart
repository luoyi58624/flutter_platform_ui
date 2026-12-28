import 'dart:async';
import 'dart:typed_data';

import 'package:win_example/src/host/machine.dart';

/// 可控的独立样本。测试和截图永远不枚举运行测试的电脑。
class TestMachine implements MachineSource {
  int roots = 0;
  int reads = 0;
  int watched = 0;
  int icons = 0;
  int samples = 0;
  int windowIcons = 0;
  final updates = StreamController<void>.broadcast(sync: true);
  Stream<List<HostEntry>> Function(String)? onDirectory;
  Future<MachineSample> Function(int)? onSample;

  static const downloads = r'D:\下载';
  static const files = [
    HostEntry('项目资料', 16, 0, 1797246000000),
    HostEntry('使用说明.txt', 0, 4096, 1797246000000),
    HostEntry('年度预算.xlsx', 0, 62749, 1797258600000),
    HostEntry('日程安排.pdf', 0, 5729187, 1797244200000),
    HostEntry('资料备份.zip', 0, 16283941, 1797158700000),
    HostEntry('链接目录', 0x410, 0, 1797158700000),
    HostEntry('隐藏项目.txt', 2, 10, 1797243600000),
  ];

  @override
  Future<List<HostLocation>> locations() async {
    roots++;
    return const [
      .new('C:\\', 'drive', label: '系统', total: 512 << 30, free: 124 << 30),
      .new('D:\\', 'drive', label: '数据', total: 1024 << 30, free: 715 << 30),
      .new(r'D:\桌面', 'desktop'),
      .new(downloads, 'downloads'),
      .new(r'D:\文档', 'documents'),
      .new(r'D:\图片', 'pictures'),
      .new(r'D:\音乐', 'music'),
      .new(r'D:\视频', 'videos'),
      .new(r'D:\3D 对象', 'objects'),
    ];
  }

  @override
  Stream<List<HostEntry>> directory(String path) {
    reads++;
    return onDirectory?.call(path) ?? .value(path.startsWith('$downloads\\') ? [] : files);
  }

  @override
  Stream<void> watch(String path) {
    final result = StreamController<void>();
    late final StreamSubscription<void> sub;
    result.onListen = () {
      watched++;
      sub = updates.stream.listen(result.add, onDone: result.close);
    };
    result.onCancel = () {
      watched--;
      return sub.cancel();
    };
    return result.stream;
  }

  @override
  Future<HostFileType?> fileType(String extension) async {
    icons++;
    return .new(switch (extension) {
      '.txt' => '文本文档',
      '.pdf' => 'PDF 文档',
      '.xlsx' => 'Microsoft Excel 工作表',
      '.zip' => '压缩(zipped)文件夹',
      _ => '文件',
    }, null);
  }

  @override
  Future<Uint8List?> windowIcon(int token) async {
    windowIcons++;
    return null;
  }

  @override
  Future<MachineSample> sample() async {
    final index = ++samples;
    return onSample?.call(index) ?? snapshot(index);
  }

  /// 数值可预测，包含相同名称的不同进程与一个只提供 PID 和线程数的进程。
  static MachineSample snapshot(int index, {int start = 101, int adapters = 3, bool managed = false}) => .new(
    uptimeMs: 7800000 + index * 1000,
    systemTicks: index * 1000000,
    idleTicks: index * 830000,
    totalRam: 16 << 30,
    availableRam: 9 << 30,
    cores: 8,
    diskRead: 180000 + (index % 5) * 34000,
    diskWrite: 128000,
    adapters: adapters,
    received: index * 30720,
    sent: index * 16384,
    processes: [
      for (final (i, name) in const [
        '资源管理器.exe',
        '记事本.exe',
        '桌面示例.exe',
        '音乐.exe',
        '桌面窗口管理器.exe',
        '服务主机.exe',
        '服务主机.exe',
        '文件索引.exe',
        '输入法.exe',
        '应用程序框架.exe',
        '运行时代理.exe',
        '运行时代理.exe',
        '音频服务.exe',
        '打印后台处理程序.exe',
      ].indexed)
        .new(
          key: (pid: 2448 + i * 134, start: start + i),
          name: name,
          hasWindow: i < 3,
          iconToken: i < 3 ? i + 1 : null,
          threads: 8 + i * 3,
          manageable: managed && i != 2,
          parentPid: 1032,
          sessionId: 1,
          handles: 220 + 24 * i,
          cpuTicks: index * (40000 ~/ (1 + i)),
          workingSet: (28 + (i * 83) % 290) << 20,
          readBytes: index * 10240 * (i % 4 + 1),
          writtenBytes: index * 4096 * (i % 3 + 1),
        ),
      const .new(key: (pid: 4, start: null), name: 'System', hasWindow: false, threads: 113),
    ],
  );
}
