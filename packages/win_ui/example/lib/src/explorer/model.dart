import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../desktop/preferences.dart';
import '../files/store.dart';

enum FileColumn {
  name('名称'),
  modified('修改日期'),
  deleted('删除日期'),
  original('原位置'),
  type('类型'),
  size('大小'),
  compressed('压缩后大小'),
  parent('文件夹路径');

  const FileColumn(this.label);
  final String label;

  String text(Entry e) => switch (this) {
    name => e.name,
    modified => e.timeText,
    deleted => e.deletedAt == null ? '' : FileStore.formatTime(e.deletedAt!),
    type => e.type,
    original => e.restoreTo?.path ?? '',
    parent => e.parent?.path ?? '',
    size => e.sizeText,
    compressed => e.compressedBytes == null ? '' : FileStore.formatBytes(e.compressedBytes!, roundUp: true),
  };
}

enum ExplorerLayout {
  huge('超大图标', 160),
  large('大图标', 88),
  medium('中等图标', 48),
  small('小图标', 16),
  list('列表', 16),
  details('详细信息', 16),
  tiles('平铺', 46),
  content('内容', 38);

  const ExplorerLayout(this.title, this.iconSize);
  final String title;
  final double iconSize;
}

enum SecondaryPane { none, preview, details }

/// 按文件身份记录历史而不是保存路径。重命名、移动后，后退仍能回到同一目录。
class ExplorerVisit {
  ExplorerVisit(this.folder, [this.query = '']);

  final Entry folder;
  final String query;
  bool recursive = true;
  bool contents = false;
  List<Entry> _selected = const [];
  String get label => query.isEmpty ? folder.name : '“$query”在${folder.name}中的搜索结果';
}

/// 单个资源管理器窗口的状态。只和共享磁盘及文件显示首选项同步；
/// 选区、排序、历史位置与视图不泄漏到其他窗口。
class ExplorerModel extends ChangeNotifier {
  ExplorerModel(this.files, this.prefs, {Entry? start, this.acceptFile}) {
    // 其他应用请求定位文件时只选中文件，不运行它，也不制造一条多余的“后退”记录。
    final target = start != null && files.available(start) ? start : null;
    _history.add(
      ExplorerVisit(
        target == null
            ? home
            : target.folder || acceptFile == null && target.browsable
            ? target
            : target.parent ?? home,
      ),
    );
    _reload();
    if (target != null && target != folder) select([target]);
    files.addListener(refresh);
    prefs.addListener(_optionsChanged);
  }

  final FileStore files;
  final DesktopPreferences prefs;

  /// 文件对话框单选模式。目录一直可见，文件按当前类型过滤；独立窗口不设此项。
  final bool Function(Entry)? acceptFile;
  final List<ExplorerVisit> _history = [];
  int _index = 0;
  late (bool, bool, bool) _displayOptions;
  int revision = 0;
  int routeRevision = 0;
  List<Entry> _rows = const [];
  final _selected = <Entry>{};
  Entry? _anchor;
  Entry? _current;
  FileColumn _sort = .name;
  bool _ascending = true;
  ExplorerLayout? _layout;

  UnmodifiableListView<ExplorerVisit> get history => UnmodifiableListView(_history);
  int get index => _index;
  ExplorerVisit get visit => _history[_index];
  String get title => visit.label;
  String get query => visit.query;
  bool get searching => query.isNotEmpty;
  Entry get folder => visit.folder;
  Entry? get archive => folder.archive;
  bool get quick => !searching && folder == files.quick;
  bool get computer => !searching && folder == files.computer;
  bool get trash => folder == files.recycle;
  Entry get home => prefs.openThisPC ? files.computer : files.quick;
  int get previous => _next(-1);
  int get next => _next(1);
  bool get canBack => previous >= 0;
  bool get canForward => next >= 0;

  /// 首页、此电脑和特殊文件夹显示的是别名。面包屑和“向上”使用同一路径。
  List<Entry> get trail {
    if (folder.parent == null) return [folder];
    final line = <Entry>[];
    for (final item in [folder, ...folder.ancestors]) {
      line.add(item);
      if (files.favorites.contains(item)) {
        line.add(files.computer);
        break;
      }
    }
    return line.reversed.toList();
  }

  Entry? get up => searching ? folder : trail.reversed.skip(1).firstOrNull;
  List<Entry> get rows => _rows;
  List<Entry> get selected => _selected.toList(growable: false);
  Entry? get current => _current;
  int get count => _selected.length;
  bool contains(Entry item) => _selected.contains(item);
  FileColumn get sort => _sort;
  bool get ascending => _ascending;
  bool get grouped => (quick || computer) && _layout == null;
  ExplorerLayout get layout => _layout ?? (grouped ? .tiles : .details);
  List<FileColumn> get columns => [
    .name,
    if (trash) ...[.original, .deleted],
    if (archive != null) .compressed,
    .modified,
    .type,
    .size,
    if (searching && !trash) .parent,
  ];

  String display(Entry entry) =>
      entry.kind == .shortcut || !prefs.showExtensions && !entry.folder ? entry.stem : entry.name;

  /// 一般的文件夹下拉显示其子目录；按“此电脑”展开也能看到挂载的已知文件夹。
  List<Entry> childrenOf(Entry parent) {
    if (parent == files.quick) return files.pinned.where(_visible).toList();
    if (parent == files.computer) return [...files.favorites, ...files.drives];
    if (parent == files.recycle) return const [];
    return parent.children.where((e) => e.folder && _visible(e)).toList()..sort(_byName);
  }

  bool _visible(Entry e) => prefs.showHidden || !e.hidden;
  (bool, bool, bool) get _options => (prefs.showHidden, prefs.showExtensions, prefs.showRecent);

  void _optionsChanged() {
    if (_displayOptions != _options) refresh();
  }

  int _next(int step) {
    for (var i = _index + step; i >= 0 && i < _history.length; i += step) {
      if (files.available(_history[i].folder)) return i;
    }
    return -1;
  }

  void back() => goTo(previous);
  void forward() => goTo(next);

  void goTo(int index) {
    if (index < 0 || index >= _history.length || index == _index || !files.available(_history[index].folder)) return;
    visit._selected = selected;
    _index = index;
    _restore();
  }

  void navigate(Entry entry) {
    if (!entry.browsable || !files.available(entry) || entry == folder && !searching) return;
    _push(ExplorerVisit(entry));
  }

  void ascend() {
    if (searching) {
      search('');
    } else if (up case final target?) {
      final child = folder;
      navigate(target);
      select([child]);
    }
  }

  /// 连续输入只占用一项历史。清空正文直接回到原目录及选区，不多出一条重复记录。
  void search(String text) {
    final term = text.trim();
    if (term == query) return;
    if (!searching) {
      _push(ExplorerVisit(folder, term));
    } else if (term.isEmpty && _index > 0 && _history[_index - 1].folder == folder) {
      _history.removeAt(_index--);
      _restore();
    } else {
      _history[_index] = ExplorerVisit(folder, term)
        ..recursive = visit.recursive
        ..contents = visit.contents;
      _restore();
    }
  }

  /// 搜索范围属于这一条历史记录。后退时恢复范围，不污染其他窗口或下一次新搜索。
  void refine({bool? recursive, bool? contents}) {
    if (!searching) return;
    if (recursive != null) visit.recursive = recursive;
    if (contents != null) visit.contents = contents;
    refresh();
  }

  void _push(ExplorerVisit target) {
    visit._selected = selected;
    _history.removeRange(_index + 1, _history.length);
    if (_history.length == 80) _history.removeAt(0);
    _history.add(target);
    _index = _history.length - 1;
    _restore();
  }

  void _restore() {
    routeRevision++;
    if (!columns.contains(_sort)) _sort = .name;
    _selected
      ..clear()
      ..addAll(visit._selected);
    _current = _anchor = _selected.firstOrNull;
    _reload();
    notifyListeners();
  }

  /// 另一个窗口回收当前目录时，回到仍存活的上级，而不是继续编辑已经失效的句柄。
  void refresh() {
    if (!files.available(folder)) {
      final previousFolder = folder.ancestors.where((p) => p.restoreTo != null).firstOrNull;
      final parent = folder.restoreTo ?? previousFolder?.restoreTo;
      _history[_index] = ExplorerVisit(parent != null && files.available(parent) ? parent : home);
      _restore();
      return;
    }
    _reload();
    notifyListeners();
  }

  void _reload() {
    revision++;
    _displayOptions = _options;
    final items = searching
        ? files
              .search(folder, query, showHidden: prefs.showHidden, recursive: visit.recursive, contents: visit.contents)
              .where((e) => !e.inTrash || e.parent == files.recycle)
              .toList()
        : quick
        ? <Entry>[...files.pinned.where(_visible), if (prefs.showRecent) ...files.recent.where(_visible)]
        : computer
        ? childrenOf(folder)
        : folder.children.where(_visible).toList();
    if (acceptFile case final accept?) {
      items.removeWhere((item) => item.inTrash || !item.folder && !accept(item));
    }
    if (!grouped) items.sort(_compare);
    _rows = List.unmodifiable(items);
    final visible = _rows.toSet();
    _selected.retainAll(visible);
    if (!visible.contains(_anchor)) _anchor = null;
    if (!visible.contains(_current)) _current = _selected.lastOrNull;
  }

  static final _parts = RegExp(r'\d+|\D+');

  /// 目录名中的数字按数值比较，例如“项目 2”排在“项目 10”之前。
  static int _byName(Entry a, Entry b) {
    final x = _parts.allMatches(a.name.toLowerCase()).iterator;
    final y = _parts.allMatches(b.name.toLowerCase()).iterator;
    while (x.moveNext()) {
      if (!y.moveNext()) return 1;
      final left = x.current[0]!;
      final right = y.current[0]!;
      if (left == right) continue;
      final n = int.tryParse(left);
      final m = int.tryParse(right);
      final order = n != null && m != null ? n.compareTo(m) : left.compareTo(right);
      if (order != 0) return order;
    }
    return y.moveNext() ? -1 : a.id.compareTo(b.id);
  }

  int _compare(Entry a, Entry b) {
    if (a.folder != b.folder) return a.folder ? -1 : 1;
    final result = switch (_sort) {
      FileColumn.name => 0,
      FileColumn.modified => a.modified.compareTo(b.modified),
      FileColumn.deleted => (a.deletedAt ?? a.modified).compareTo(b.deletedAt ?? b.modified),
      FileColumn.size => a.folder ? 0 : a.bytes.compareTo(b.bytes),
      FileColumn.compressed => (a.compressedBytes ?? 0).compareTo(b.compressedBytes ?? 0),
      _ => _sort.text(a).compareTo(_sort.text(b)),
    };
    return (result == 0 ? _byName(a, b) : result) * (_ascending ? 1 : -1);
  }

  void order(FileColumn column, {bool? ascending}) {
    if (!columns.contains(column)) return;
    _ascending = ascending ?? (column == _sort ? !_ascending : true);
    _sort = column;
    if (grouped) _layout = .details;
    refresh();
  }

  void changeView(ExplorerLayout? view) {
    if (_layout == view) return;
    _layout = view;
    refresh();
  }

  void select(Iterable<Entry> items) {
    final wanted = (acceptFile == null ? items : items.take(1)).toSet();
    _selected
      ..clear()
      ..addAll(_rows.where(wanted.contains));
    _anchor = _current = _selected.lastOrNull;
    notifyListeners();
  }

  void selectAll() => select(_rows);
  void invert() => select(_rows.where((e) => !_selected.contains(e)));

  /// 键盘与鼠标使用同一个锚点；按住 Shift 来回移动不会不断扩大原始范围。
  void point(Entry item, {bool control = false, bool shift = false, bool keyboard = false}) {
    final end = _rows.indexOf(item);
    if (end < 0) return;
    _current = item;
    if (shift && acceptFile == null) {
      final start = _rows.indexOf(_anchor ??= _rows.first);
      if (!control) _selected.clear();
      _selected.addAll(start <= end ? _rows.getRange(start, end + 1) : _rows.getRange(end, start + 1));
    } else if (control && acceptFile == null) {
      if (!keyboard) {
        _anchor = item;
        if (!_selected.remove(item)) _selected.add(item);
      }
    } else {
      _anchor = item;
      _selected
        ..clear()
        ..add(item);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    files.removeListener(refresh);
    prefs.removeListener(_optionsChanged);
    super.dispose();
  }
}
