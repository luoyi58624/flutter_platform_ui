part of 'store.dart';

/// 历史项保存虚拟条目的身份而非路径。文件改名、移动后仍能定位到当前版本。
class FileClip {
  FileClip._(this.id, Iterable<Entry> source, this.pinned) : entries = List.unmodifiable(source);

  final int id;
  final List<Entry> entries;
  final bool pinned;
}

/// 一次多选复制只占一个位置。按最近复制排序，固定只影响清除与淘汰，
/// 不会让旧条目抢走下一次 Ctrl+V 的内容。永远留一个位置给新的复制操作。
class FileClipboardHistory {
  FileClipboardHistory._(this._available, this._changed);

  final bool Function(Entry) _available;
  final VoidCallback _changed;
  final _items = <FileClip>[];
  static const capacity = 12;
  int _next = 0;
  bool _enabled = false;

  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    if (!value) _items.clear();
    _changed();
  }

  bool get canPin => _items.where((item) => item.pinned).length < capacity - 1;
  bool get canClear => _items.any((item) => !item.pinned);

  bool _clear({required bool keepPinned}) {
    final count = _items.length;
    _items.removeWhere((c) => !keepPinned || !c.pinned);
    return count != _items.length;
  }

  /// 回收、撤销暂时隐藏条目；永久删除才移除引用，防止清空回收站后继续占用容量。
  Iterable<FileClip> get visible sync* {
    for (final clip in _items) {
      if (clip.entries.every(_available)) {
        yield clip;
      } else {
        final live = clip.entries.where(_available);
        if (live.isNotEmpty) yield FileClip._(clip.id, live, clip.pinned);
      }
    }
  }

  void _remember(List<Entry> roots) {
    if (!_enabled) return;
    final index = _items.indexWhere((c) => c.entries.length == roots.length && c.entries.every(roots.contains));
    final existing = index < 0 ? null : _items.removeAt(index);
    if (_items.length == capacity) _items.removeAt(_items.lastIndexWhere((c) => !c.pinned));
    _items.insert(0, FileClip._(existing?.id ?? ++_next, roots, existing?.pinned ?? false));
  }

  void _purge(bool Function(Entry) keep) {
    for (var i = _items.length - 1; i >= 0; i--) {
      final clip = _items[i];
      if (clip.entries.every(keep)) continue;
      final live = clip.entries.where(keep);
      if (live.isEmpty) {
        _items.removeAt(i);
      } else {
        _items[i] = FileClip._(clip.id, live, clip.pinned);
      }
    }
  }

  void togglePin(int id) {
    final index = _items.indexWhere((c) => c.id == id);
    if (index < 0) return;
    final clip = _items[index];
    if (!clip.pinned && !canPin) return;
    _items[index] = FileClip._(clip.id, clip.entries, !clip.pinned);
    _changed();
  }

  void remove(int id) {
    final index = _items.indexWhere((c) => c.id == id);
    if (index < 0) return;
    _items.removeAt(index);
    _changed();
  }
}
