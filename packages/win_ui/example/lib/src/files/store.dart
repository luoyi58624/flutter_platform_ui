import 'dart:collection';
import 'dart:convert';

import 'package:archive/archive.dart' as zip;
import 'package:flutter/foundation.dart';

part 'archive.dart';
part 'clipboard.dart';
part 'seed.dart';
part 'query.dart';
part 'transfer.dart';

/// 示例的虚拟项目。它们只存在于当前会话，不保存宿主路径或系统句柄。
enum FileKind {
  location('系统文件夹'),
  drive('本地磁盘'),
  folder('文件夹'),
  text('文本文档'),
  sheet('Excel 工作表'),
  word('Word 文档'),
  slide('PowerPoint 演示文稿'),
  image('JPG 文件'),
  pdf('PDF 文档'),
  archive('压缩(zipped)文件夹'),
  app('应用程序'),
  shortcut('快捷方式');

  const FileKind(this.label);
  final String label;
}

/// 虚拟文件或目录的身份在重命名、移动和撤销间保持稳定。外部只能经由 [FileStore] 写入。
class Entry {
  Entry._(
    this.id,
    this._name,
    this.kind,
    this._parent,
    this._modified, {
    DateTime? created,
    this.protected = false,
    this.icon,
    this.address,
    this.driveBytes = 0,
    this.initialUsed = 0,
    this.target,
    this.png,
    this._text = '',
    this._bytes = 0,
    this._hidden = false,
  }) : created = created ?? _modified;

  final int id;
  final DateTime created;
  final FileKind kind;
  final bool protected;
  final String? icon;
  final String? address;
  final int driveBytes, initialUsed;
  final String? target;

  /// 示范桌面自己编码的 PNG。复制文件时共享不可变字节，不重复解码或访问宿主路径。
  final Uint8List? png;
  Uint8List? _zip;
  int? _compressed;

  /// ZIP 内容和 PNG 一样在内存内保存；只读字节可在副本和撤销记录间共享。
  Uint8List? get zipBytes => _zip;

  /// 压缩包是一个文件，但可以在资源管理器中进入；其成员只能通过提取获得可写副本。
  bool get browsable => folder || kind == .archive;
  Entry? get archive => kind == .archive ? this : parent?.archive;
  bool get packed => parent?.archive != null;
  int? get compressedBytes => packed ? _compressed : null;
  final List<Entry> _children = [];
  String _name, _text;
  int _bytes;
  DateTime _modified;
  Entry? _parent, _restoreTo;
  String? _originalName;
  DateTime? _deletedAt;
  bool _readOnly = false, _hidden;

  String get name => _name;
  String get text => _text;
  DateTime get modified => _modified;
  Entry? get parent => _parent;
  DateTime? get deletedAt => _deletedAt;
  Entry? get restoreTo => _restoreTo;
  bool get readOnly => _readOnly || packed;
  bool get hidden => _hidden;
  bool get folder => kind == .location || kind == .drive || kind == .folder;
  bool get writable => folder && kind != .location && !readOnly && !inTrash;
  bool get inTrash => _restoreTo != null || (_parent?.inTrash ?? false);
  List<Entry> get children => UnmodifiableListView(_children);
  int get bytes => folder ? _children.fold(0, (n, e) => n + e.bytes) : _bytes;
  int get freeBytes => (driveBytes - initialUsed - bytes).clamp(0, driveBytes);
  int get count => _children.fold(0, (n, e) => n + 1 + (e.folder ? e.count : 0));

  /// 地址栏既接受本地化的显示名，也接受磁盘分隔符路径。
  String get path {
    if (kind == .drive) return '$address\\';
    if (parent == null || kind == .location) return name;
    final prefix = parent!.path;
    return '$prefix${prefix.endsWith('\\') ? '' : '\\'}${address ?? name}';
  }

  String get type => png != null
      ? 'PNG 文件'
      : kind == .text && name.toLowerCase().endsWith('.md')
      ? 'Markdown 文档'
      : kind.label;
  String get extension {
    if (folder) return '';
    final pos = name.lastIndexOf('.');
    return pos > 0 ? name.substring(pos) : '';
  }

  String get stem => name.substring(0, name.length - extension.length);
  String get sizeText => folder ? '' : FileStore.formatBytes(bytes, roundUp: true);
  String get timeText => FileStore.formatTime(modified);

  Iterable<Entry> get ancestors sync* {
    for (Entry? parent = _parent; parent != null; parent = parent._parent) {
      yield parent;
    }
  }

  Iterable<Entry> get descendants sync* {
    for (final entry in _children) {
      yield entry;
      if (entry.folder) yield* entry.descendants;
    }
  }

  @override
  String toString() => 'Entry($id: $path)';
}

/// 可展示给用户的操作失败原因。失败的批量命令不会只改动部分文件。
class const FileProblem(final String message) implements Exception {
  @override
  String toString() => message;
}

/// 每个操作只记录受影响条目的前后状态，目录内容不深拷贝，也不重新生成文件标识。
typedef _Revision = ({
  String name,
  Entry? parent,
  DateTime modified,
  String text,
  int bytes,
  Uint8List? zip,
  bool readOnly,
  bool hidden,
  Entry? restoreTo,
  String? originalName,
  DateTime? deletedAt,
  int index,
});
typedef _Journal = Map<Entry, _Revision>;
typedef _Change = ({String title, _Journal before, _Journal after});

/// 桌面、地址栏、回收站和编辑器共用的内存文件系统。
class FileStore extends ChangeNotifier {
  FileStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _seed();
  }
  final DateTime Function() _clock;
  int _next = 0;
  int _revision = 0;

  /// 确认文件冲突期间源、目标或剪贴板可能被另一个窗口改动，不能继续使用旧决定。
  @override
  void notifyListeners() {
    _revision++;
    super.notifyListeners();
  }

  late final Entry quick,
      computer,
      recycle,
      network,
      system,
      data,
      card,
      profile,
      desktop,
      documents,
      downloads,
      pictures,
      music,
      videos,
      objects,
      captures;
  final List<Entry> _pinned = [], _recent = [];
  final _accessed = <Entry, DateTime>{};
  final _programs = <String, ({Entry image, Entry directory})>{};
  final _undo = <_Change>[], _redo = <_Change>[];
  List<Entry> _clipboard = const [];
  bool _cut = false;
  bool recordVisits = true;
  late final clips = FileClipboardHistory._(available, notifyListeners);

  /// 仅记录当前桌面内复制的虚拟条目，从不读取或写入宿主剪贴板。
  bool get historyEnabled => clips.enabled;
  set historyEnabled(bool value) => clips.enabled = value;

  /// 历史条目指向原文件，改名保留，回收后不再可以粘贴。
  List<List<Entry>> get clipboardHistory => [for (final clip in clips.visible) clip.entries];

  /// “此电脑”挂载的已知文件夹。与用户目录共享身份，而非在文件树中创建一套重复内容。
  late final List<Entry> favorites = List.unmodifiable([
    objects,
    videos,
    pictures,
    documents,
    downloads,
    music,
    desktop,
  ]);
  bool get cardInserted => card.parent == computer;

  /// 可选功能的主程序。卸载只移除已登记的受保护映像，目录中的用户文档原样保留。
  Entry? program(String target) => _programs[target]?.image;

  void setProgramAvailable(String target, bool installed) {
    final program = _programs[target];
    if (program == null || available(program.image) == installed) return;
    if (installed) {
      _requireTarget(program.directory);
      final problem = validateName(program.directory, program.image.name);
      if (problem != null) throw FileProblem('无法重新安装：$problem');
    }
    _attach(program.image, installed ? program.directory : null);
    notifyListeners();
  }

  List<Entry> get drives => [system, data, if (cardInserted) card];

  /// 只读相机存储卡不加入撤销链。拔出后现有窗口随可用性变更退回安全位置；
  /// 已复制到本地磁盘的文件仍保有独立身份。
  void insertCard(bool inserted) {
    if (cardInserted == inserted) return;
    _attach(card, inserted ? computer : null);
    notifyListeners();
  }

  List<Entry> get pinned => _pinned.where(available).toList();
  List<Entry> get recent => _recent.where(available).take(20).toList();
  DateTime? accessed(Entry item) => _accessed[item];

  /// 从内部应用的稳定标识取回项目。与全局搜索不同，显式打开压缩包成员时允许进入 ZIP 树。
  Entry? byId(int id) {
    final pending = [computer, network];
    while (pending.isNotEmpty) {
      final item = pending.removeLast();
      if (item.id == id) return item;
      if (item.browsable) pending.addAll(item._children);
    }
    return null;
  }

  List<Entry> get clipboard => _clipboard.where(available).toList();
  bool isCut(Entry entry) => _cut && _clipboard.contains(entry);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  String get undoLabel => canUndo ? '撤销${_undo.last.title}' : '撤销';
  String get redoLabel => canRedo ? '重做${_redo.last.title}' : '重做';

  /// 已从目录树断开的旧句柄不可用。撤销或还原后同一引用重新生效。
  bool available(Entry entry, {bool allowTrash = false}) {
    if (!allowTrash && entry.inTrash) return false;
    final root = entry.ancestors.lastOrNull ?? entry;
    return root == computer || root == network || root == quick || root == recycle;
  }

  static String formatBytes(int bytes, {bool roundUp = false}) {
    if (roundUp) return bytes == 0 ? '0 KB' : '${((bytes + 1023) ~/ 1024)} KB';
    if (bytes < 1024) return '$bytes 字节';
    const units = ['KB', 'MB', 'GB', 'TB'];
    var n = bytes / 1024;
    var u = 0;
    while (n >= 1024 && u < units.length - 1) {
      n /= 1024;
      u++;
    }
    return '${n.toStringAsFixed(n >= 100 ? 0 : 1)} ${units[u]}';
  }

  static String formatTime(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${time.year}/${time.month}/${time.day}  ${two(time.hour)}:${two(time.minute)}';
  }

  /// 地址栏及运行对话框共用解析；不转交给操作系统。
  Entry? resolve(String input, {Entry? from}) {
    final value = input.trim().replaceAll('/', '\\').replaceAll('"', '').toLowerCase();
    if (value.isEmpty) return null;
    final segments = value.split('\\').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return system;
    final named = <String, Entry>{
      for (final entry in [computer, quick, network, recycle, profile, ...drives, ...favorites])
        entry.name.toLowerCase(): entry,
      for (final entry in [...drives, ...favorites])
        if (entry.address != null) entry.address!.toLowerCase(): entry,
      'shell:desktop': desktop,
      'shell:downloads': downloads,
      'shell:personal': documents,
      'shell:my pictures': pictures,
      'shell:my music': music,
      'shell:my video': videos,
      'shell:3d objects': objects,
      'shell:recyclebinfolder': recycle,
      '%userprofile%': profile,
      'this pc': computer,
      '电脑': computer,
      '资源管理器': quick,
      'c': system,
      'd': data,
    };
    final initial = named[segments.first];
    Entry? current = initial ?? from ?? computer;
    for (final segment in segments.skip(initial == null ? 0 : 1)) {
      if (current == null) return null;
      if (segment == '.') continue;
      if (segment == '..') {
        current = current.parent ?? current;
        continue;
      }
      final candidates = current == computer
          ? [...favorites, ...drives]
          : current == quick
          ? pinned
          : current._children;
      current = candidates
          .where((e) => e.name.toLowerCase() == segment || e.address?.toLowerCase() == segment)
          .firstOrNull;
    }
    return current;
  }

  /// 深度优先，保持目录中的先后次序。隐藏和排除条件在进入每个子树前判断一次。
  Iterable<Entry> _walk(Entry scope, bool showHidden, Set<int> exclude) sync* {
    bool skip(Entry item) => !showHidden && item.hidden || exclude.contains(item.id);
    if (skip(scope) || scope.ancestors.any(skip)) return;
    final stack = [scope._children.iterator];
    while (stack.isNotEmpty) {
      final siblings = stack.last;
      if (!siblings.moveNext()) {
        stack.removeLast();
        continue;
      }
      final item = siblings.current;
      if (skip(item)) continue;
      yield item;
      if (item.folder && item._children.isNotEmpty) stack.add(item._children.iterator);
    }
  }

  /// 关键字求交，支持引号、通配符、负词及种类、扩展名、修改日期、大小、正文等筛选。
  /// [exclude] 排除整棵子树；[recursive] 关闭时只查当前层，不扫描子目录。
  Iterable<Entry> search(
    Entry location,
    String query, {
    bool showHidden = false,
    Set<int> exclude = const {},
    bool recursive = true,
    bool contents = false,
  }) sync* {
    final scope = location == quick ? computer : location;
    Iterable<Entry> level() {
      if (exclude.contains(location.id)) return const [];
      final children = location == computer
          ? [...favorites, ...drives]
          : location == quick
          ? [...pinned, ...recent]
          : location._children;
      return children.where(
        (item) =>
            !exclude.contains(item.id) &&
            (showHidden || !item.hidden) &&
            !item.ancestors.any((a) => exclude.contains(a.id) || !showHidden && a.hidden),
      );
    }

    final entries = recursive ? _walk(scope, showHidden, exclude) : level();
    final text = query.trim();
    if (text.isEmpty || text == '*') {
      yield* entries;
    } else {
      final filter = _FileQuery(text, _clock(), contents);
      yield* entries.where(filter.matches);
    }
  }

  void visit(Entry item) {
    if (!recordVisits || !available(item) || item.folder || item.packed) return;
    _recent.remove(item);
    _recent.insert(0, item);
    _accessed[item] = _clock();
    notifyListeners();
  }

  void clearRecent() {
    if (_recent.isEmpty) return;
    _recent.clear();
    _accessed.clear();
    notifyListeners();
  }

  void pin(Entry folder, bool value) {
    if (!folder.folder || !available(folder)) return;
    _pinned.remove(folder);
    if (value) _pinned.add(folder);
    notifyListeners();
  }

  /// 系统保留名、非法字符、重名均在修改前拦截，大小写不敏感。
  String? validateName(Entry parent, String name, {Entry? except}) {
    if (name.trim().isEmpty || name.length > 255) return '名称需要包含 1 至 255 个字符。';
    if (RegExp(r'[\\/:*?"<>|\x00-\x1f]|[. ]$').hasMatch(name)) return '名称不能包含 \\ / : * ? " < > |，不能以句点或空格结尾。';
    if (RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9]) *(?:\.|$)', caseSensitive: false).hasMatch(name)) {
      return '该名称由系统保留，请使用其他名称。';
    }
    if (parent._children.any((e) => e != except && e.name.toLowerCase() == name.toLowerCase())) {
      return '此位置已经有名为“$name”的项目。';
    }
    return null;
  }

  String unique(Entry parent, String name, {bool folder = false}) {
    var candidate = name;
    final split = folder ? -1 : name.lastIndexOf('.');
    final stem = split > 0 ? name.substring(0, split) : name;
    final suffix = split > 0 ? name.substring(split) : '';
    var index = 2;
    while (parent._children.any((e) => e.name.toLowerCase() == candidate.toLowerCase())) {
      candidate = '$stem (${index++})$suffix';
    }
    return candidate;
  }

  void _requireTarget(Entry parent) {
    if (!available(parent) || !parent.writable) throw const FileProblem('无法在此位置写入，请选择可写的文件夹。');
  }

  void _requireEditable(Entry item) {
    if (!available(item) || item.protected || item.readOnly) throw FileProblem('无法修改“${item.name}”。');
  }

  Entry create(Entry parent, {FileKind kind = .folder, String? name, String text = '', String? target}) {
    _requireTarget(parent);
    if (kind == .drive || kind == .location) throw const FileProblem('不能新建系统位置。');
    final title =
        name ??
        unique(parent, switch (kind) {
          .folder => '新建文件夹',
          .shortcut => '新建快捷方式.lnk',
          .archive => '新建压缩文件夹.zip',
          _ => '新建文本文档.txt',
        });
    final message = validateName(parent, title);
    if (message != null) throw FileProblem(message);
    final item = Entry._(
      ++_next,
      title,
      kind,
      null,
      _clock(),
      text: text,
      bytes: utf8.encode(text).length,
      target: target,
    );
    if (kind == .archive) _encodeArchive(item);
    _edit('新建', [item], () => _attach(item, parent));
    return item;
  }

  void rename(Entry item, String name) {
    _requireEditable(item);
    if (item.name == name) return;
    final message = validateName(item.parent!, name, except: item);
    if (message != null) throw FileProblem(message);
    _edit('重命名', [item], () => item._name = name);
  }

  /// 只接收当前桌面或虚拟相机捕获的图像，入库时断开调用者的可写字节引用。
  Entry saveCapture(Entry directory, String name, Uint8List data, {bool photo = false}) {
    _requireTarget(directory);
    if (data.length < 24 || ByteData.sublistView(data).getUint32(0) != 0x89504e47) {
      throw const FileProblem('未能获得有效的 PNG 图像。');
    }
    final title = unique(directory, name);
    final problem = validateName(directory, title);
    if (problem != null) throw FileProblem(problem);
    final item = Entry._(
      ++_next,
      title,
      .image,
      null,
      _clock(),
      png: Uint8List.fromList(data).asUnmodifiableView(),
      bytes: data.length,
    );
    _edit(photo ? '保存照片' : '保存屏幕截图', [item], () => _attach(item, directory));
    return item;
  }

  void setAttributes(Entry item, {bool? readOnly, bool? hidden}) =>
      applyProperties([item], readOnly: readOnly, hidden: hidden);

  /// 属性表中一次“应用”对应一次撤销。多选时 null 代表保留该属性各自的原值。
  /// 在整批验证完之前不能改名，避免无效名称导致只读或隐藏标记被部分写入。
  void applyProperties(Iterable<Entry> entries, {String? name, bool? readOnly, bool? hidden}) {
    final items = entries.toSet();
    if (items.isEmpty) return;
    if (items.any((e) => e.protected || e.packed || !available(e))) {
      throw const FileProblem('无法更改该项目的属性。');
    }
    if (name != null) {
      if (items.length != 1) throw const FileProblem('一次只能更改一个名称。');
      final item = items.single;
      if (name != item.name) {
        if (item.readOnly && readOnly != false) throw const FileProblem('请先取消只读属性。');
        final error = validateName(item.parent!, name, except: item);
        if (error != null) throw FileProblem(error);
      }
    }
    final affected = items
        .where(
          (e) =>
              name != null && name != e.name ||
              readOnly != null && readOnly != e.readOnly ||
              hidden != null && hidden != e.hidden,
        )
        .toList();
    if (affected.isEmpty) return;
    _edit('属性', affected, () {
      for (final item in affected) {
        item._name = name ?? item.name;
        item._readOnly = readOnly ?? item._readOnly;
        item._hidden = hidden ?? item.hidden;
      }
    });
  }

  void save(Entry item, String text) {
    _requireEditable(item);
    if (item.browsable || item.kind == .image || item.kind == .app || item.kind == .shortcut) {
      throw const FileProblem('不能将此项目作为文本保存。');
    }
    _edit('保存', [item], () {
      item._text = text;
      item._bytes = utf8.encode(text).length;
      item._modified = _clock();
    });
  }

  /// 嵌套选择只处理最外层。不会将其子项目再复制一次。
  List<Entry> _roots(Iterable<Entry> entries) {
    final set = entries.toSet();
    return set.where((e) => !e.ancestors.any(set.contains)).toList();
  }

  void copy(Iterable<Entry> entries, {bool cut = false}) {
    final roots = _roots(entries);
    if (roots.isEmpty) return;
    for (final entry in roots) {
      if (!available(entry) || entry.kind == .location || entry.kind == .drive) throw const FileProblem('系统位置不能放入剪贴板。');
      if (cut) _requireEditable(entry);
    }
    _clipboard = roots;
    _cut = cut;
    if (!cut) clips._remember(roots);
    notifyListeners();
  }

  void clearClipboard({bool includeHistory = false, bool keepPinned = false}) {
    final changed = includeHistory && clips._clear(keepPinned: keepPinned);
    if (_clipboard.isEmpty && !changed) return;
    _clipboard = const [];
    _cut = false;
    notifyListeners();
  }

  /// 只做校验、规划和冲突检测。此时还没有生成副本，也不会消费剪切标记。
  FileTransfer planPaste(Entry parent) {
    final entries = clipboard;
    if (entries.isEmpty) throw const FileProblem('剪贴板中没有可粘贴的项目。');
    return FileTransfer._(this, entries, parent, move: _cut, clipboard: true);
  }

  /// 拖放和“复制到 / 移动到”不经由剪贴板，目标有同名目录时递归合并。
  FileTransfer planTransfer(Iterable<Entry> entries, Entry parent, {required bool move}) =>
      FileTransfer._(this, entries, parent, move: move);

  List<Entry> paste(Entry parent) => planPaste(parent).apply(FileChoice.keepBoth);

  /// 非交互命令保留两个项目。指定名称时不隐式重命名，也不覆盖已有项目。
  List<Entry> transfer(Iterable<Entry> entries, Entry parent, {required bool move, String? name}) =>
      FileTransfer._(this, entries, parent, move: move, name: name, merge: false).apply(FileChoice.keepBoth);

  /// 先在离线树中复制，再整体挂到目标目录；即使是空目录也只产生一条可撤销记录。
  /// 备份不能进入源目录内部，不会在原位置留下半份快照。
  Entry snapshot(Entry source, Entry destination, {required String name}) {
    _requireTarget(destination);
    if (source.kind != .folder || !available(source)) throw const FileProblem('源文件夹不可用。');
    if (source == destination || destination.ancestors.contains(source)) {
      throw const FileProblem('请选择“文档”以外的备份位置。');
    }
    final target = unique(destination, name, folder: true);
    final error = validateName(destination, target);
    if (error != null) throw FileProblem(error);
    final copy = Entry._(++_next, target, .folder, null, _clock());
    for (final item in source._children) {
      _attach(_duplicate(item), copy);
    }
    _edit('备份', [copy], () => _attach(copy, destination));
    return copy;
  }

  Entry _duplicate(Entry source) {
    final item =
        Entry._(
            ++_next,
            source.name,
            source.kind,
            null,
            source.modified,
            created: _clock(),
            text: source.text,
            bytes: source._bytes,
            icon: source.icon,
            target: source.target,
            png: source.png,
            hidden: source.hidden,
          )
          .._readOnly = source._readOnly
          .._zip = source._zip
          .._compressed = source._compressed;
    for (final child in source._children) {
      _attach(_duplicate(child), item);
    }
    return item;
  }

  void recycleItems(Iterable<Entry> entries) {
    final roots = _roots(entries);
    if (roots.isEmpty) return;
    roots.forEach(_requireEditable);
    _edit('删除', roots, () {
      for (final item in roots) {
        item._restoreTo = item.parent;
        item._originalName = item.name;
        item._deletedAt = _clock();
        item._name = unique(recycle, item.name, folder: item.folder);
        _attach(item, recycle);
      }
    });
  }

  void restore(Iterable<Entry> entries) {
    final items = entries.toSet();
    if (items.isEmpty) return;
    if (items.any((e) => e.parent != recycle)) throw const FileProblem('只能还原回收站中的项目。');
    // 先删子文件、再删父目录时，两者是回收站里的平级项。全选还原仍应恢复原树。
    final ordered = <Entry>{};
    void includeParents(Entry item) {
      if (ordered.contains(item)) return;
      final original = item._restoreTo!;
      if (items.contains(original)) includeParents(original);
      for (final ancestor in original.ancestors) {
        if (items.contains(ancestor)) includeParents(ancestor);
      }
      ordered.add(item);
    }

    items.forEach(includeParents);
    _edit('还原', items, () {
      for (final item in ordered) {
        final old = item._restoreTo!;
        final parent = available(old) && old.writable ? old : desktop;
        item._name = unique(parent, item._originalName!, folder: item.folder);
        item._restoreTo = null;
        item._deletedAt = null;
        item._originalName = null;
        _attach(item, parent);
      }
    });
  }

  /// 永久删除只允许处理回收站。清空撤销链，避免重放旧操作复活文件。
  void purge(Iterable<Entry> entries) {
    final roots = entries.toSet();
    if (roots.isEmpty) return;
    if (roots.any((e) => e.parent != recycle)) throw const FileProblem('请先将这些项目移入回收站。');
    for (final item in roots) {
      _attach(item, null);
    }
    _undo.clear();
    _redo.clear();
    _pinned.removeWhere((item) => !available(item, allowTrash: true));
    _recent.removeWhere((item) => !available(item, allowTrash: true));
    _accessed.removeWhere((item, _) => !available(item, allowTrash: true));
    clips._purge((item) => available(item, allowTrash: true));
    _clipboard = _clipboard.where(available).toList();
    notifyListeners();
  }

  void _attach(Entry item, Entry? parent) {
    item._parent?._children.remove(item);
    item._parent = parent;
    parent?._children.add(item);
  }

  _Journal _capture(Iterable<Entry> items) => {
    for (final e in items)
      e: (
        name: e.name,
        parent: e.parent,
        modified: e.modified,
        text: e.text,
        bytes: e._bytes,
        zip: e._zip,
        readOnly: e._readOnly,
        hidden: e.hidden,
        restoreTo: e._restoreTo,
        originalName: e._originalName,
        deletedAt: e.deletedAt,
        index: e.parent?._children.indexOf(e) ?? -1,
      ),
  };

  void _edit(String title, Iterable<Entry> entries, VoidCallback operation) {
    final before = _capture(entries);
    try {
      operation();
    } catch (_) {
      _apply(before);
      rethrow;
    }
    _undo.add((title: title, before: before, after: _capture(before.keys)));
    if (_undo.length > 50) _undo.removeAt(0);
    _redo.clear();
    notifyListeners();
  }

  /// 先统一摘除再按原顺序插回，不让跨目录的批量操作改变同级项目次序。
  void _apply(_Journal revisions) {
    final items = revisions.keys.toList();
    for (final item in items) {
      _attach(item, null);
    }
    items.sort((a, b) => revisions[a]!.index.compareTo(revisions[b]!.index));
    for (final item in items) {
      final rev = revisions[item]!;
      item
        .._name = rev.name
        .._parent = rev.parent
        .._modified = rev.modified
        .._text = rev.text
        .._bytes = rev.bytes
        .._zip = rev.zip
        .._hidden = rev.hidden
        .._readOnly = rev.readOnly
        .._restoreTo = rev.restoreTo
        .._originalName = rev.originalName
        .._deletedAt = rev.deletedAt;
      final siblings = rev.parent?._children;
      if (siblings != null) siblings.insert(rev.index.clamp(0, siblings.length), item);
    }
  }

  void undo() {
    if (!canUndo) return;
    final action = _undo.removeLast();
    _apply(action.before);
    _redo.add(action);
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    final action = _redo.removeLast();
    _apply(action.after);
    _undo.add(action);
    notifyListeners();
  }
}
