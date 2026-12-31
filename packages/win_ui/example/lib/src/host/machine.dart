import 'dart:typed_data';

/// 本机读取边界。只有额外实现 MachineControl 的数据源才会显示真实操作入口。
abstract interface class MachineSource {
  /// 此电脑下可用的本地卷与当前用户的已知文件夹。
  Future<List<HostLocation>> locations();

  /// 非递归枚举。订阅者取消时释放尚未读完的原生游标。
  Stream<List<HostEntry>> directory(String path);

  /// 仅在目录已成功打开后订阅；事件仅用来触发刷新，不把文件名写入日志。
  Stream<void> watch(String path);

  /// 只按小写扩展名查询系统关联，不解析真实文件、可执行文件或快捷方式。
  Future<HostFileType?> fileType(String extension);

  /// 窗口类图标只使用最近一次采样发出的临时标记，不能按 PID、句柄或文件路径查询。
  Future<Uint8List?> windowIcon(int token);

  /// 一次性读取进程和系统计数器；采样频率由可见的任务管理器窗口负责。
  Future<MachineSample> sample();
}

/// 可直接显示的错误，不携带用户路径或底层平台异常。
class const MachineProblem(final String message) implements Exception;

/// 只接受盘符起始的本地绝对路径。Windows 端还会验证驱动器和每一级目录属性。
abstract final class LocalPath {
  static final _drive = RegExp(r'^[a-zA-Z]:\\');
  static final _invalid = RegExp(r'[<>:"/|?*\x00-\x1f]');
  static final _device = RegExp(r'^(con(in\$|out\$)?|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³])$', caseSensitive: false);

  /// 创建和改名只接受单个 Windows 名称；原生端仍会独立验证。
  static String? validateName(String name) {
    if (name.isEmpty || name.trim().isEmpty) return '请输入名称。';
    if (name.length > 255) return '名称不能超过 255 个字符。';
    if (name.contains('\\') || _invalid.hasMatch(name)) return r'名称不能包含以下字符：\ / : * ? " < > |';
    if (name.endsWith('.') || name.endsWith(' ')) return '名称不能以句点或空格结尾。';
    if (_device.hasMatch(name.split('.').first.trimRight())) return '此名称为 Windows 设备保留。';
    return null;
  }

  /// 保留目录名大小写，统一分隔符、根目录尾斜杠及盘符。
  static String? parse(String text) {
    var path = text.replaceAll('/', '\\');
    if (path.length == 2 && path[1] == ':') path += '\\';
    if (!_drive.hasMatch(path)) return null;
    path = path[0].toUpperCase() + path.substring(1);
    if (path.length > 3 && path.endsWith('\\')) path = path.substring(0, path.length - 1);
    if (path.length > 3) {
      for (final part in path.substring(3).split('\\')) {
        if (validateName(part) != null) return null;
      }
    }
    return path;
  }

  static String child(String path, String name) => path.endsWith('\\') ? '$path$name' : '$path\\$name';

  static String? parent(String path) {
    if (path.length <= 3) return null;
    final index = path.lastIndexOf('\\');
    return path.substring(0, index <= 2 ? 3 : index);
  }
}

/// 只在外壳的固定入口使用这些标识。路径由 Windows 返回，不根据虚拟磁盘猜测。
enum HostPlace {
  desktop('桌面'),
  downloads('下载'),
  documents('文档'),
  pictures('图片');

  const HostPlace(this.title);
  final String title;
}

/// 已知文件夹和磁盘使用系统返回的实际地址，而非从用户名拼接。
class const HostLocation(
  final String path,
  final String kind, {
  final String label = '',
  final int? total,
  final int? free,
}) {
  bool get drive => kind == 'drive';
  String get name => switch (kind) {
    'drive' => '${label.isEmpty ? '本地磁盘' : label} (${path.substring(0, 2)})',
    'desktop' => '桌面',
    'downloads' => '下载',
    'documents' => '文档',
    'pictures' => '图片',
    'music' => '音乐',
    'videos' => '视频',
    'objects' => '3D 对象',
    _ => path,
  };

  String get icon => switch (kind) {
    'objects' => 'objects3d',
    'music' => 'musicFolder',
    _ => kind,
  };
}

/// 目录枚举直接带回的元数据，不为每一行再读取一次文件。
class const HostEntry(
  final String name,
  final int attributes,
  final int bytes,
  final int modifiedMs, {

  /// FILETIME 原始值。缺失时仍能浏览，不允许对未知身份的文件执行操作。
  final int? created,
}) {
  static final _suffix = RegExp(r'\.[a-z0-9_+-]{1,32}$');
  bool get folder => attributes & 0x10 != 0;
  bool get hidden => attributes & 0x2 != 0;
  bool get system => attributes & 0x4 != 0;
  bool get readOnly => attributes & 0x1 != 0;
  bool get reparse => attributes & 0x400 != 0;
  String get extension {
    if (folder) return '';
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return '';
    final ext = name.substring(dot).toLowerCase();
    return _suffix.hasMatch(ext) ? ext : '';
  }
}

class const HostFileType(final String name, final Uint8List? png);

/// 进程标识包含创建时间。不能仅凭 PID 复用上一个进程的选中状态或计数器。
typedef ProcessKey = ({int pid, int? start});

/// 原始累计计数。受保护进程的部分指标可能缺失，不能替换为零。
class const ProcessSample({
  required final ProcessKey key,
  required final String name,
  required final bool hasWindow,
  required final int threads,
  final int? cpuTicks,
  final int? workingSet,
  final int? readBytes,
  final int? writtenBytes,
  final int? iconToken,
  final bool manageable = false,
  final int? parentPid,
  final int? handles,
  final int? sessionId,
});

/// Windows 原始快照。系统时间包含空闲时间，物理磁盘速率独立于进程逻辑 I/O。
class const MachineSample({
  required final int uptimeMs,
  required final int systemTicks,
  required final int idleTicks,
  required final int totalRam,
  required final int availableRam,
  required final int cores,
  required final List<ProcessSample> processes,
  final double? diskRead,
  final double? diskWrite,
  final int? adapters,
  final int? received,
  final int? sent,
});
