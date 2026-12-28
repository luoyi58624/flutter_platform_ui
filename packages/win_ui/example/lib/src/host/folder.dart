import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'machine.dart';

enum HostOrder { name, modified, type, size }

/// 同一目录可出现在“文档”和盘符两棵树下，展开状态互不影响。
typedef HostBranch = ({String origin, String path});

/// 每次枚举只归一化一次名称。排序比较与连续键入筛选条件不再反复分配小写字符串。
class _IndexedEntry(final HostEntry entry) {
  late final String name = entry.name.toLowerCase();
  late final String extension = entry.extension;
}

/// 请求只回填自己的缓存项。即便等待期间被淘汰，也不会覆盖同一后缀的新请求。
class _FileTypeEntry {
  _FileTypeEntry(Future<HostFileType?> request) : value = request {
    unawaited(request.then<void>((type) => value = type, onError: (Object _) => value = null));
  }

  FutureOr<HostFileType?> value;
}

/// 单个本机窗口的导航、分页以及当前目录订阅。null 表示“此电脑”。
/// 这里从不构造模拟文件，也不把路径传给 DesktopSession 的运行、历史或剪贴板。
class HostFolder(final MachineSource source, {String? reveal}) extends ChangeNotifier {
  String? _initialTarget = reveal;
  final _history = <String?>[null];
  int _index = 0;
  int _generation = 0;
  int _route = 0;
  bool _visible = false;
  bool _dirty = false;
  StreamSubscription<List<HostEntry>>? _scan;
  StreamSubscription<void>? _watch;
  Timer? _debounce;
  final _types = <String, _FileTypeEntry>{};
  final _branches = <HostBranch, List<HostEntry>?>{};
  final _branchReads = <HostBranch, StreamSubscription<List<HostEntry>>>{};
  final _unavailable = <HostBranch>{};
  int _treeRevision = 0;

  /// 仅目录结构变化时让导航树重建，不跟随主列表的排序、搜索和选中状态刷新。
  int get treeRevision => _treeRevision;

  /// 未读取或正在读取时返回 null。读取完成后仅包含普通文件夹，不会跟随联接。
  List<HostEntry>? children(HostBranch branch) => _branches[branch];
  bool unavailable(HostBranch branch) => _unavailable.contains(branch);

  /// 只枚举用户展开的一级。当前目录复用已有分页结果；收起即取消未完成的读取。
  void expand(HostBranch branch) {
    if (!_visible || _branches.containsKey(branch) || LocalPath.parse(branch.path) != branch.path) return;
    _branches[branch] = null;
    _loadBranch(branch);
    _treeRevision++;
    notifyListeners();
  }

  void _loadBranch(HostBranch branch) {
    if (branch.path == path && !loading && error == null) {
      _branches[branch] = _folders(_entries.map((e) => e.entry));
      return;
    }
    final items = <HostEntry>[];
    void finish(bool failed) {
      if (_branchReads.remove(branch) == null || !_visible) return;
      if (failed) {
        _unavailable.add(branch);
      } else {
        _branches[branch] = items..sort(_byName);
      }
      _treeRevision++;
      notifyListeners();
    }

    _branchReads[branch] = source
        .directory(branch.path)
        .listen(
          (page) => items.addAll(page.where(_browsable)),
          onDone: () => finish(false),
          onError: (Object _) => finish(true),
          cancelOnError: true,
        );
  }

  static bool _browsable(HostEntry entry) => entry.folder && !entry.reparse;
  static int _byName(HostEntry a, HostEntry b) => a.name.compareTo(b.name);
  List<HostEntry> _folders(Iterable<HostEntry> entries) => entries.where(_browsable).toList()..sort(_byName);

  /// 主列表的 F5、目录监视和文件操作也要同步到已展开的侧栏。
  void _refreshBranches() {
    List<HostEntry>? folders;
    for (final key in _branches.keys) {
      if (key.path != path) continue;
      unawaited(_branchReads.remove(key)?.cancel());
      _unavailable.remove(key);
      _branches[key] = folders ??= _folders(_entries.map((e) => e.entry));
    }
    if (folders != null) _treeRevision++;
  }

  /// 收起一个分支时一并取消它的后代，不能误伤同名前缀或另一个挂载点的读取。
  void collapse(HostBranch? branch, {bool notify = true}) {
    if (_branches.isEmpty) return;
    final prefix = branch == null ? null : LocalPath.child(branch.path, '');
    final removed = _branches.keys.where((key) {
      if (branch == null || key == branch) return true;
      return key.origin == branch.origin && key.path.startsWith(prefix!);
    }).toList();
    if (removed.isEmpty) return;
    for (final key in removed) {
      _branches.remove(key);
      _unavailable.remove(key);
      unawaited(_branchReads.remove(key)?.cancel());
    }
    _treeRevision++;
    if (notify) notifyListeners();
  }

  String? get path => _history[_index];
  bool get canBack => _index > 0;
  bool get canForward => _index < _history.length - 1;
  int get route => _route;
  String? error;
  bool manualRefresh = false;
  bool loading = false;
  bool showHidden = false;
  String query = '';
  HostOrder order = .name;
  bool ascending = true;
  final _selection = <String>{};
  String? _anchor;
  String? _current;
  int selectionRevision = 0;
  int revealRevision = 0;
  List<String>? _reveal;
  Map<String, HostEntry> _visibleItems = const {};

  String? get selected => _current;
  set selected(String? value) {
    _current = _anchor = value;
    _selection
      ..clear()
      ..addAll([?value]);
    selectionRevision++;
  }

  Iterable<String> get selection => _selection;
  HostEntry? get current => _visibleItems[_current];
  List<HostEntry> get chosen => [for (final name in _selection) ?_visibleItems[name]];

  /// 在展示顺序中扩选。右键已有多选的一行只移动焦点，不丢弃其他选中项。
  void select(HostEntry? entry, {bool extend = false, bool toggle = false, bool contextMenu = false}) {
    final name = entry?.name;
    if (name == null) {
      selected = null;
    } else if (contextMenu && _selection.contains(name)) {
      _current = name;
    } else if (extend && _anchor != null && _visibleItems.containsKey(_anchor)) {
      final a = rows.indexOf(_visibleItems[_anchor]!);
      final b = rows.indexOf(_visibleItems[name]!);
      if (!toggle) _selection.clear();
      for (var i = a < b ? a : b; i <= (a > b ? a : b); i++) {
        _selection.add(rows[i].name);
      }
      _current = name;
    } else if (toggle) {
      if (!_selection.remove(name)) _selection.add(name);
      _current = _anchor = _selection.contains(name) ? name : _selection.lastOrNull;
    } else {
      if (_current == name && _selection.length == 1) return;
      selected = name;
    }
    selectionRevision++;
    notifyListeners();
  }

  void selectAll() {
    _selection
      ..clear()
      ..addAll(_visibleItems.keys);
    _current = _anchor = _selection.firstOrNull;
    selectionRevision++;
    notifyListeners();
  }

  /// 等最后一页再定位，避免首屏还没有目标行时错误清空选区。
  void revealAfterRefresh(List<String> names) {
    _reveal = names;
    refresh();
  }

  List<HostLocation> locations = const [];
  List<_IndexedEntry> _entries = const [];
  List<HostEntry> rows = const [];

  /// 仅可见行请求系统小图标。相同扩展名共享在途请求，完成后同步返回结果（含无图标的空结果）。
  FutureOr<HostFileType?> typeOf(String suffix) {
    final hit = _types.remove(suffix);
    if (_types.length >= 128) _types.remove(_types.keys.first);
    final entry = _types[suffix] = hit ?? .new(source.fileType(suffix));
    return entry.value;
  }

  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    if (_visible) {
      refresh();
      for (final key in _branches.keys) {
        if (key.path != path && _branches[key] == null && !_unavailable.contains(key)) _loadBranch(key);
      }
    } else {
      _stop();
      for (final scan in _branchReads.values) {
        unawaited(scan.cancel());
      }
      _branchReads.clear();
    }
  }

  void back() {
    if (canBack) _move(_index - 1);
  }

  void forward() {
    if (canForward) _move(_index + 1);
  }

  void up() {
    if (path case final folder?) open(LocalPath.parent(folder));
  }

  /// 返回 false 时保留当前位置，地址栏可就地提示并继续编辑。
  bool open(String? value) {
    final target = value == null ? null : LocalPath.parse(value);
    if (value != null && target == null) return false;
    if (target == path) {
      refresh();
      return true;
    }
    _history.length = _index + 1;
    if (_history.length >= 100) _history.removeAt(0);
    _history.add(target);
    _move(_history.length - 1);
    return true;
  }

  void _move(int index) {
    _stop();
    _initialTarget = null;
    _reveal = null;
    _route++;
    _index = index;
    selected = null;
    _visibleItems = const {};
    manualRefresh = false;
    query = '';
    _entries = const [];
    rows = const [];
    refresh();
  }

  void _stop() {
    _generation++;
    _dirty = loading = false;
    _debounce?.cancel();
    _debounce = null;
    unawaited(_scan?.cancel());
    unawaited(_watch?.cancel());
    _scan = null;
    _watch = null;
  }

  void refresh() {
    if (!_visible) return;
    _debounce?.cancel();
    _debounce = null;
    _dirty = false;
    final generation = ++_generation;
    unawaited(_scan?.cancel());
    _scan = null;
    loading = true;
    error = null;
    notifyListeners();
    final current = path;
    if (current == null) {
      unawaited(_roots(generation));
      return;
    }

    final pending = <_IndexedEntry>[];
    var first = true;
    var published = 0;
    _scan = source
        .directory(current)
        .listen(
          (page) {
            if (_generation != generation) return;
            pending.addAll(page.map(_IndexedEntry.new));
            if (!first) return;
            first = false;
            // Windows 已验证每一级目录且成功打开后才允许订阅。先显示首屏，
            // 后续页合并后只排序一次，避免累计分页时的二次方开销。
            if (_watch == null) _subscribe(current);
            if (_entries.isEmpty && page.isNotEmpty) {
              _entries = pending.toList()..sort(_compare);
              published = pending.length;
              _filter();
            }
          },
          onError: (Object reason) => _failed(generation, reason),
          cancelOnError: true,
          onDone: () {
            if (_generation != generation) return;
            _scan = null;
            loading = false;
            if (published != 0 && pending.length == published && _reveal == null) {
              _refreshBranches();
              notifyListeners();
            } else {
              _entries = pending..sort(_compare);
              _refreshBranches();
              _filter();
            }
            if (_dirty) _changed();
          },
        );
  }

  Future<void> _roots(int generation) async {
    try {
      final result = await source.locations();
      if (_generation != generation) return;
      locations = result;
      loading = false;
      final file = _initialTarget;
      _initialTarget = null;
      if (file != null && HostPlace.values.any((p) => p.name == file)) {
        final target = locations.where((e) => e.kind == file).firstOrNull;
        if (target != null) {
          open(target.path);
          return;
        }
        error = '此系统文件夹不在可用的本地磁盘上。';
      }
      if (file != null && LocalPath.parse(file) == file && file.length > 3) {
        open(LocalPath.parent(file));
        _reveal = [file.split('\\').last];
        return;
      }
      notifyListeners();
    } on Exception catch (reason) {
      _failed(generation, reason);
    }
  }

  void _failed(int generation, Object reason) {
    if (_generation != generation) return;
    _stop();
    selected = null;
    _visibleItems = const {};
    _reveal = null;
    if (path == null) locations = const [];
    _entries = const [];
    rows = const [];
    error = reason is MachineProblem ? reason.message : '无法读取此位置，请刷新重试。';
    notifyListeners();
  }

  void _subscribe(String current) {
    final route = _route;
    manualRefresh = false;
    void unavailable() {
      if (!_visible || _route != route) return;
      _watch = null;
      manualRefresh = true;
      notifyListeners();
    }

    try {
      _watch = source
          .watch(current)
          .listen((_) => _changed(), onError: (Object _) => unavailable(), onDone: unavailable, cancelOnError: true);
    } on Exception {
      unavailable();
    }
  }

  /// 连续写入只合并为一次刷新，扫描期间的变化在完成后补读，不饿死长目录。
  void _changed() {
    if (!_visible) return;
    if (loading) {
      _dirty = true;
      return;
    }
    _debounce ??= Timer(const .new(milliseconds: 350), refresh);
  }

  void toggleHidden() {
    showHidden = !showHidden;
    _treeRevision++;
    _filter();
  }

  void search(String text) {
    if (query == text) return;
    query = text;
    _filter();
  }

  void sort(HostOrder column, bool direction) {
    if (order == column && ascending == direction) return;
    order = column;
    ascending = direction;
    if (_entries.length > 1) _entries.sort(_compare);
    _filter();
  }

  void _filter() {
    final needle = query.trim().toLowerCase();
    rows = [
      for (final e in _entries)
        if ((showHidden || !e.entry.hidden && !e.entry.system) && (needle.isEmpty || e.name.contains(needle))) e.entry,
    ];
    final previous = _visibleItems;
    _visibleItems = {for (final e in rows) e.name: e};
    final target = _reveal;
    if (!loading && target != null) {
      _reveal = null;
      _selection
        ..clear()
        ..addAll(target.where(_visibleItems.containsKey));
      _current = _anchor = _selection.firstOrNull;
      revealRevision++;
    } else {
      _selection.removeWhere(
        (name) =>
            !_visibleItems.containsKey(name) ||
            previous[name] != null && previous[name]?.created != _visibleItems[name]?.created,
      );
      if (!_selection.contains(_current)) _current = _selection.firstOrNull;
      if (!_visibleItems.containsKey(_anchor)) _anchor = _current;
    }
    selectionRevision++;
    notifyListeners();
  }

  int _compare(_IndexedEntry a, _IndexedEntry b) {
    if (a.entry.folder != b.entry.folder) return a.entry.folder ? -1 : 1;
    final byField = switch (order) {
      .name => 0,
      .modified => a.entry.modifiedMs.compareTo(b.entry.modifiedMs),
      .type => a.extension.compareTo(b.extension),
      .size => a.entry.bytes.compareTo(b.entry.bytes),
    };
    final result = byField != 0 ? byField : a.name.compareTo(b.name);
    return ascending ? result : -result;
  }

  @override
  void dispose() {
    _visible = false;
    _stop();
    collapse(null, notify: false);
    _types.clear();
    super.dispose();
  }
}
