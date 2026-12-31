import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel, MissingPluginException, PlatformException;

import 'control.dart';
import 'machine.dart';

/// 仅 Windows runner 注册这一通道。获取入口不探测磁盘、不启动进程采样。
abstract final class HostPlatform {
  static MachineSource? get current => Platform.isWindows ? const WindowsMachine() : null;
}

/// 和 windows/runner/host 中的协议一一对应。枚举和采样不启动操作线程。
class const WindowsMachine() implements MachineControl {
  static const _channel = MethodChannel('win_example/host');

  static Future<List<Object?>> _read(String method, [Object? argument]) async {
    try {
      final result = await _channel.invokeListMethod<Object?>(method, argument);
      if (result == null) throw const MachineProblem('本机没有返回数据。');
      return result;
    } on MissingPluginException {
      throw const MachineProblem('此版本没有本机接口，请重新构建 Windows 示例。');
    } on PlatformException catch (error) {
      if (method.startsWith('edit') || method.startsWith('task')) {
        throw MachineProblem(_actionError(error));
      }
      throw MachineProblem(switch (error.details) {
        2 || 3 => '找不到指定的路径。',
        5 => '没有访问此文件夹的权限。',
        15 || 21 => '设备未就绪或已断开。',
        161 || 267 => '请输入本地磁盘中的完整文件夹路径。',
        1920 => '不跟随联接、符号链接或云端占位目录。',
        _ => switch (error.code) {
          'expired' || 'busy' => '目录读取已中断，请刷新重试。',
          'snapshot' || 'counters' => '暂时无法读取系统计数器。',
          _ => '本机数据暂时不可用，请刷新重试。',
        },
      });
    }
  }

  static String _actionError(PlatformException error) => switch (error.code) {
    'identity' || 'gone' => '原进程已退出或已被替换，请重新选择。',
    'protected' => '无法管理此进程。只能操作当前用户会话内的非关键进程。',
    'noWindow' => '该进程没有可用的主窗口。',
    'foreground' => 'Windows 未允许切换前台窗口，请从系统任务栏切换。',
    'exiting' => '已请求结束进程，仍在等待系统释放资源。',
    'program' => '请选择本机程序或输入完整文件路径，不支持命令行参数。',
    'name' => '文件名无效，请使用其他名称。',
    'clipboard' => '无法访问 Windows 剪贴板，请稍后重试。',
    'noFiles' => '剪贴板中没有可粘贴的本地文件或文件夹。',
    'clipboardChanged' => '剪贴板内容已改变，请重新粘贴。',
    'recursive' => '不能将文件夹复制或移动到它自己或其子文件夹中。',
    'same' => '源文件夹与目标文件夹相同。',
    'limit' => '请选择 1 至 4096 个项目后再操作。',
    'noRecycle' => '此位置无法使用回收站，已停止操作。',
    'expiredRestore' => '还原记录已失效，请在 Windows 回收站中检查项目。',
    'partial' => '只完成了部分操作，请检查源文件夹和目标文件夹。',
    _ => switch (error.details) {
      2 || 3 || 1006 => '原文件或文件夹已不存在或已被替换，请刷新后重试。',
      5 || 1314 || 740 => '没有执行这项操作的权限。',
      15 || 21 => '设备未就绪或已断开。',
      32 || 33 => '文件或文件夹正在使用，请关闭占用它的程序后重试。',
      80 || 183 => '已存在同名文件或文件夹，请使用其他名称。',
      112 => '目标磁盘空间不足。',
      123 || 161 || 267 => '请指定本地磁盘上的有效绝对路径。',
      206 => '文件名或路径太长。',
      1155 => '没有关联的程序可以打开此文件。',
      1223 => '操作已取消。',
      1920 => '不跟随联接、符号链接或云端占位文件。',
      _ => 'Windows 未能完成此操作，请刷新后检查项目状态。',
    },
  };

  @override
  Future<List<HostLocation>> locations() async {
    final rows = await _read('locations');
    return [
      for (final row in rows.cast<List<Object?>>())
        if (LocalPath.parse(row[0]! as String) case final path?)
          .new(
            path,
            row[1]! as String,
            label: row.length > 2 ? row[2]! as String : '',
            total: row.length > 3 ? row[3] as int? : null,
            free: row.length > 4 ? row[4] as int? : null,
          ),
    ];
  }

  @override
  Stream<List<HostEntry>> directory(String path) async* {
    final local = LocalPath.parse(path);
    if (local == null) throw const MachineProblem('请输入本地磁盘中的完整文件夹路径。');
    var cursor = 0;
    try {
      do {
        final data = cursor == 0 ? await _read('directory', local) : await _read('next', cursor);
        cursor = data[0]! as int;
        final rows = data[1]! as List<Object?>;
        yield [
          for (final row in rows.cast<List<Object?>>())
            .new(
              row[0]! as String,
              row[1]! as int,
              row[2]! as int,
              row[3]! as int,
              created: row.length > 4 ? row[4] as int? : null,
            ),
        ];
      } while (cursor != 0);
    } finally {
      if (cursor != 0) {
        // 取消订阅时仍可能有一页在途；拿到返回的游标后再关闭，不掩盖原始错误。
        try {
          await _channel.invokeMethod<void>('close', cursor);
        } on PlatformException {
          // 主机也会在枚举过期或窗口关闭时回收游标。
        } on MissingPluginException {
          // 宿主已销毁。
        }
      }
    }
  }

  @override
  Stream<void> watch(String path) {
    final local = LocalPath.parse(path);
    if (local == null) throw const MachineProblem('不是本地磁盘路径。');
    return Directory(local).watch().map<void>((_) {});
  }

  @override
  Future<HostFileType?> fileType(String extension) async {
    try {
      final type = await _read('fileType', extension);
      return .new(type[0]! as String, type[1] as Uint8List?);
    } on MachineProblem {
      return null;
    }
  }

  @override
  Future<Uint8List?> windowIcon(int token) async {
    try {
      final data = await _read('windowIcon', token);
      return data.single as Uint8List?;
    } on MachineProblem {
      return null;
    }
  }

  @override
  Future<MachineSample> sample() async {
    final data = await _read('sample');
    final rows = data[11]! as List<Object?>;
    return .new(
      uptimeMs: data[0]! as int,
      systemTicks: data[1]! as int,
      idleTicks: data[2]! as int,
      totalRam: data[3]! as int,
      availableRam: data[4]! as int,
      cores: data[5]! as int,
      diskRead: data[6] as double?,
      diskWrite: data[7] as double?,
      adapters: data[8] as int?,
      received: data[9] as int?,
      sent: data[10] as int?,
      processes: [
        for (final row in rows.cast<List<Object?>>())
          .new(
            key: (pid: row[0]! as int, start: row[1] as int?),
            name: row[2]! as String,
            hasWindow: row[3]! as bool,
            threads: row[4]! as int,
            cpuTicks: row[5] as int?,
            workingSet: row[6] as int?,
            readBytes: row[7] as int?,
            writtenBytes: row[8] as int?,
            iconToken: row[9] as int?,
            manageable: row.length > 10 && row[10] == true,
            parentPid: row.length > 11 ? row[11] as int? : null,
            handles: row.length > 12 ? row[12] as int? : null,
            sessionId: row.length > 13 ? row[13] as int? : null,
          ),
      ],
    );
  }

  static String _local(String path) => LocalPath.parse(path) ?? (throw const MachineProblem('请输入本地绝对路径。'));

  static String _leaf(String name) {
    if (LocalPath.validateName(name) case final reason?) throw MachineProblem(reason);
    return name;
  }

  static List<Object> _item(HostItem item) {
    final path = _local(item.path);
    if (item.created <= 0 || LocalPath.parent(path) == null) throw const MachineProblem('无法确认该项目的身份。');
    return [path, item.created];
  }

  @override
  Future<void> create(String folder, String name, {required bool directory}) async {
    await _read('editCreate', [_local(folder), _leaf(name), directory]);
  }

  @override
  Future<void> rename(HostItem item, String name) async {
    await _read('editRename', [_item(item), _leaf(name)]);
  }

  @override
  Future<void> openFile(HostItem item) async {
    await _read('editOpen', _item(item));
  }

  @override
  Future<void> copyFiles(List<HostItem> items, {required bool cut}) async {
    await _read(cut ? 'editCut' : 'editCopy', items.map(_item).toList());
  }

  @override
  Future<HostPaste> inspectPaste() async {
    final data = await _read('editClipboard');
    return .new(data[0]! as int, data[1]! as bool, (data[2]! as List<Object?>).cast<String>());
  }

  @override
  Future<List<String>> paste(String folder, HostPaste preview) async =>
      (await _read('editPaste', [_local(folder), preview.sequence])).cast<String>();

  @override
  Future<int?> recycle(List<HostItem> items) async =>
      (await _read('editRecycle', items.map(_item).toList())).firstOrNull as int?;

  @override
  Future<List<String>> restore(int ticket) async => (await _read('editRestore', ticket)).cast<String>();

  static List<int> _process(ProcessKey key) {
    final start = key.start;
    if (key.pid <= 4 || start == null || start <= 0) throw const MachineProblem('无法确认该进程的身份。');
    return [key.pid, start];
  }

  @override
  Future<TaskInfo> taskInfo(ProcessKey key) async {
    final data = await _read('taskInfo', _process(key));
    final index = data[1]! as int;
    return .new(data[0]! as String, index < 0 ? null : TaskPriority.values.elementAtOrNull(index));
  }

  @override
  Future<void> actOnTask(ProcessKey key, TaskAction action) async {
    await _read(switch (action) {
      .switchTo => 'taskSwitch',
      .close => 'taskClose',
      .end => 'taskEnd',
    }, _process(key));
  }

  @override
  Future<void> setPriority(ProcessKey key, TaskPriority level) async {
    await _read('taskPriority', [..._process(key), level.index]);
  }

  @override
  Future<String?> browseTask() async => (await _read('taskBrowse')).firstOrNull as String?;

  @override
  Future<void> runTask(String program) async {
    await _read('taskRun', program);
  }
}
