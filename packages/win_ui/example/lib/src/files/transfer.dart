part of 'store.dart';

enum FileChoice { replace, skip, keepBoth }

/// 同名但不同身份的两个条目。目录和受保护的目标永远不能按文件替换。
class const FileCollision._(final Entry source, final Entry target) {
  bool get canReplace => !source.folder && !target.folder && !target.protected && !target.readOnly;
}

typedef _Send = ({Entry source, Entry parent, FileCollision? conflict});

/// 一个传送计划只能提交一次。目录先按名称递归配对，叶子冲突交给调用者决定；
/// 真正写入在 [apply] 中一次完成，取消对话框只需丢弃这个计划。
class FileTransfer {
  FileTransfer._(
    this._fs,
    Iterable<Entry> entries,
    this.destination, {
    required this.move,
    this._clipboard = false,
    bool merge = true,
    String? name,
  }) : _revision = _fs._revision,
       _name = name,
       sources = List.unmodifiable(_fs._roots(entries)) {
    _fs._requireTarget(destination);
    if (name != null) {
      if (sources.length != 1) throw const FileProblem('只能为单个项目指定名称。');
      final problem = _fs.validateName(destination, name, except: move ? sources.single : null);
      if (problem != null) throw FileProblem(problem);
    }
    for (final source in sources) {
      if (!_fs.available(source) || source.kind == .drive || source.kind == .location) {
        throw const FileProblem('不能传送系统位置。');
      }
      if (destination == source || destination.ancestors.contains(source)) {
        throw const FileProblem('目标文件夹不能是源文件夹或它的子文件夹。');
      }
      _plan(source, destination, merge: merge);
    }
  }

  final FileStore _fs;
  final int _revision;
  final String? _name;
  final bool _clipboard;
  final bool move;
  final Entry destination;
  final List<Entry> sources;
  final _sends = <_Send>[];
  final _merged = <Entry, Entry>{};
  final _claimed = <Entry>{};
  final _conflicts = <FileCollision>[];
  bool _used = false;

  List<FileCollision> get conflicts => UnmodifiableListView(_conflicts);

  void _plan(Entry source, Entry parent, {required bool merge}) {
    if (move) _fs._requireEditable(source);
    final same = parent == source.parent;
    if (move && same && (_name == null || _name == source.name)) return;
    FileCollision? conflict;
    // 同目录 Ctrl+C / Ctrl+V 是创建副本。搜索结果可能选出多个同名项，
    // 一个目标最多只能被一个源替换，其余源在提交时分配不同的名称。
    if (!same && merge) {
      final key = source.name.toLowerCase();
      final match = parent._children.where((e) => e.name.toLowerCase() == key).firstOrNull;
      if (match != null && !sources.contains(match) && !source.ancestors.contains(match) && _claimed.add(match)) {
        if (source.folder && match.writable) {
          for (final child in source._children) {
            _plan(child, match, merge: true);
          }
          _merged[source] = match;
          return;
        }
        conflict = FileCollision._(source, match);
        _conflicts.add(conflict);
      }
    }
    _sends.add((source: source, parent: parent, conflict: conflict));
  }

  /// [choices] 按源文件身份覆盖整批决定。部分跳过的剪切保留原目录和未移动项；
  /// 目标文件、移动前的树和目录顺序在一次撤销中一起还原。
  List<Entry> apply(FileChoice choice, {Map<Entry, FileChoice> choices = const {}}) {
    if (_used || _revision != _fs._revision) throw const FileProblem('文件或剪贴板已更改，请重新执行操作。');
    final replace = <Entry>[];
    final transfers = <_Send>[];
    for (final send in _sends) {
      if (send.conflict case final conflict?) {
        switch (choices[send.source] ?? choice) {
          case .skip:
            continue;
          case .replace:
            if (!conflict.canReplace) throw FileProblem('无法替换“${conflict.target.name}”。请保留两者或跳过。');
            replace.add(conflict.target);
          case .keepBoth:
            break;
        }
      }
      transfers.add(send);
    }
    _used = true;
    final copies = {for (final send in transfers) send.source: move ? send.source : _fs._duplicate(send.source)};
    // 深层目录先处理；只摘除移动后为空的目录，不能把被跳过的子项一起摘除。
    final removed = <Entry>{};
    if (move) {
      for (final source in _merged.keys) {
        if (source._children.every((e) => copies.containsKey(e) || removed.contains(e))) removed.add(source);
      }
    }
    final result = <Entry>[];
    for (final source in sources) {
      if (_merged[source] case final target?) {
        if (removed.contains(source) || transfers.any((e) => e.source.ancestors.contains(source))) result.add(target);
      } else if (copies[source] case final item?) {
        result.add(item);
      } else if (move && source.parent == destination) {
        result.add(source);
      }
    }
    void updateClipboard() {
      if (!move || !_clipboard) return;
      _fs._clipboard = sources
          .where((e) => e.parent != destination && !removed.contains(e) && !copies.containsKey(e))
          .toList();
      _fs._cut = _fs._clipboard.isNotEmpty;
    }

    if (copies.isNotEmpty || removed.isNotEmpty) {
      _fs._edit(move ? '移动' : '复制', [...replace, ...copies.values, ...removed], () {
        for (final target in replace) {
          _fs._attach(target, null);
        }
        for (final send in transfers) {
          final item = copies[send.source]!;
          item._name = _name ?? _fs.unique(send.parent, item.name, folder: item.folder);
          if (item.parent != send.parent) _fs._attach(item, send.parent);
        }
        for (final folder in removed) {
          _fs._attach(folder, null);
        }
        updateClipboard();
      });
    } else if (_clipboard && move && result.isNotEmpty) {
      updateClipboard();
      _fs.notifyListeners();
    }
    return result;
  }
}
