import 'machine.dart';

/// Windows 原生操作的显式能力。模拟磁盘、Web、仅能读取快照的实现均不持有它。
abstract interface class MachineControl implements MachineSource {
  /// 在指定本地目录新建文件夹或空文件；已存在的同名项目不会被覆盖。
  Future<void> create(String folder, String name, {required bool directory});

  /// 仅更改最后一级名称，不隐式移动或替换其他文件。
  Future<void> rename(HostItem item, String name);

  /// 通过 Windows 默认关联打开经用户选择的文件。
  Future<void> openFile(HostItem item);

  /// 写入 Windows 文件剪贴板；剪切本身不移动文件。
  Future<void> copyFiles(List<HostItem> items, {required bool cut});

  /// 用户请求粘贴时才读取系统文件列表。预览不读取任何文档内容。
  Future<HostPaste> inspectPaste();

  /// 只粘贴已确认的那一版剪贴板，返回系统解决重名后的实际名称。
  Future<List<String>> paste(String folder, HostPaste preview);

  /// 送到系统回收站。系统提供恢复信息时返回一次性凭据，不提供永久删除命令。
  Future<int?> recycle(List<HostItem> items);

  /// 只还原由本窗口移入回收站的项目，不操作 Windows 全局撤销记录。
  Future<List<String>> restore(int ticket);

  /// 仅用户要求查看属性或打开文件位置时查询映像路径。
  Future<TaskInfo> taskInfo(ProcessKey key);

  /// 切换窗口、请求正常关闭，或强制结束经过确认的单个进程。
  Future<void> actOnTask(ProcessKey key, TaskAction action);

  /// 普通调度优先级，不开放实时或高优先级。
  Future<void> setPriority(ProcessKey key, TaskPriority level);

  /// 只选择本地文件，不运行。
  Future<String?> browseTask();

  /// 打开一份本地文件或启动一个程序，不解析命令行。
  Future<void> runTask(String program);
}

/// 一条不可变的操作目标，选择和确认后不能按刷新后的行号重新解析。
typedef HostItem = ({String path, int created});

/// 粘贴前展示的 Windows 文件列表及对应的剪贴板版本。
class const HostPaste(final int sequence, final bool move, final List<String> paths);

class const TaskInfo(final String path, final TaskPriority? priority);

enum TaskAction { switchTo, close, end }

enum TaskPriority {
  low('低'),
  belowNormal('低于正常'),
  normal('正常'),
  aboveNormal('高于正常');

  const TaskPriority(this.label);
  final String label;
}
