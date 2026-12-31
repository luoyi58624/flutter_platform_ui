import 'package:win_example/src/host/control.dart';
import 'package:win_example/src/host/machine.dart';

import 'source.dart';

/// 操作测试的命令记录器：只改内存快照，不接触宿主文件、剪贴板和进程。
class ControlSource extends TestMachine implements MachineControl {
  ControlSource() {
    onSample = (index) async => TestMachine.snapshot(index, start: start, managed: true);
    onDirectory = (path) => .value(List.of(folders[path] ?? []));
  }

  int start = 134417160000000000;
  int created = 900;
  static const app = r'D:\下载\记事本.exe';
  static const text = r'D:\下载\使用说明.txt';
  final folders = <String, List<HostEntry>>{
    TestMachine.downloads: [
      for (final (index, file) in TestMachine.files.indexed)
        .new(file.name, file.attributes, file.bytes, file.modifiedMs, created: 100 + index),
      const .new('记事本.exe', 0, 98304, 1797246000000, created: 120),
    ],
  };
  final calls = <Object>[];
  HostPaste clipboard = const .new(42, false, [r'D:\项目\笔记.txt']);
  String? browse = app;
  Future<void> Function()? beforePaste;

  @override
  Future<void> create(String folder, String name, {required bool directory}) async {
    calls.add(('new', folder, name, directory));
    folders[folder]!.add(.new(name, directory ? 16 : 0, 0, 1797246000000, created: ++created));
  }

  @override
  Future<void> rename(HostItem item, String name) async {
    calls.add(('rename', item, name));
    final rows = folders[LocalPath.parent(item.path)]!;
    final index = rows.indexWhere((e) => e.created == item.created);
    final old = rows[index];
    rows[index] = .new(name, old.attributes, old.bytes, old.modifiedMs, created: old.created);
  }

  @override
  Future<void> openFile(HostItem item) async => calls.add(('open', item));

  @override
  Future<void> copyFiles(List<HostItem> items, {required bool cut}) async {
    calls.add(cut ? 'cut' : 'copy');
    calls.addAll(items);
    clipboard = .new(clipboard.sequence + 1, cut, items.map((e) => e.path).toList());
  }

  @override
  Future<HostPaste> inspectPaste() async {
    calls.add('preview');
    return clipboard;
  }

  @override
  Future<List<String>> paste(String folder, HostPaste preview) async {
    calls.add(('paste', folder, preview.sequence));
    await beforePaste?.call();
    if (preview.sequence != clipboard.sequence) throw const MachineProblem('剪贴板内容已改变，请重新粘贴。');
    return preview.paths.map((p) => p.split('\\').last).toList();
  }

  @override
  Future<int?> recycle(List<HostItem> items) async {
    calls.add('recycle');
    calls.addAll(items);
    for (final item in items) {
      folders[LocalPath.parent(item.path)]!.removeWhere((e) => e.created == item.created);
    }
    return 567;
  }

  @override
  Future<List<String>> restore(int ticket) async {
    calls.add(('restore', ticket));
    return ['会议纪要'];
  }

  @override
  Future<TaskInfo> taskInfo(ProcessKey key) async {
    calls.add(('info', key));
    return const .new(app, .normal);
  }

  @override
  Future<void> actOnTask(ProcessKey key, TaskAction action) async => calls.add((action, key));

  @override
  Future<void> setPriority(ProcessKey key, TaskPriority level) async => calls.add((level, key));

  @override
  Future<String?> browseTask() async {
    calls.add('browse');
    return browse;
  }

  @override
  Future<void> runTask(String program) async => calls.add(('run', program));
}
