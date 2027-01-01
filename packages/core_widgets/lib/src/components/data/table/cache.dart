part of 'table.dart';

const _tableCacheSchema = 1;
const _tableStorageName = 'el_ui_tables';
const _tableStoragePrefix = 'table.v1.';

abstract final class _TableCacheBackend {
  static final ElStorageGroup _group = ElStorageGroup(key: 'el_ui_table');
  static ElStorage? _storage;
  static Future<void>? _openingStorage;
  static int _users = 0;

  // ElStorage 已持有打开的配置。只暂存未提交的修改，同一表格以最后一次操作为准，null 表示删除。
  static final _pending = <String, Object?>{};
  static const _fallbackLimit = 64;

  static void retain() => _users++;

  static void release() {
    assert(_users > 0);
    _users--;
    _closeIfIdle();
  }

  /// 最后一个使用者离开后落盘并释放已加载的整张配置表，不删除持久化记录。
  static void _closeIfIdle() {
    if (_users != 0 || _storage == null) return;
    try {
      _group.close(_tableStorageName);
      _storage = null;
    } catch (_) {
      // 关闭时写盘失败，保留仍打开的存储供下次重试。
    }
  }

  static Future<void> ensureStorage() {
    if (_storage != null && _pending.isEmpty) return Future.value();
    return _openingStorage ??= Future.microtask(_openStorage);
  }

  static Future<void> _openStorage() async {
    try {
      final storage = _storage ??= await _group.open(_tableStorageName);
      _pending.forEach((key, value) => _apply(storage, key, value));
      _pending.clear();
    } catch (_) {
      // 打不开存储时仅保留最近修改的表格。正常打开期间不丢弃排队的写入。
      while (_pending.length > _fallbackLimit) {
        _pending.remove(_pending.keys.first);
      }
    } finally {
      _openingStorage = null;
      _closeIfIdle();
    }
  }

  /// 同步快照优先于磁盘。先检查结构，具体列的值在恢复时逐项验证。
  static _TableCachedState? read(String? key) {
    if (key == null) return null;
    try {
      final raw = _pending.containsKey(key) ? _pending[key] : _storage?.getItem<Object?>(key);
      if (raw case {
        'schema': _tableCacheSchema,
        'order': List order,
        'visibility': Map visibility,
        'widths': Map widths,
      }) {
        final fixed = raw['fixed'];
        return (
          order: order.whereType<String>(),
          visibility: visibility,
          widths: widths,
          fixed: fixed is Map ? fixed : const {},
          sortKey: raw['sortKey'],
          sortAscending: raw['sortAscending'],
        );
      }
    } catch (_) {
      // 读取失败时仍按当前列定义显示。
    }
    return null;
  }

  static void _apply(ElStorage storage, String key, Object? value) {
    if (value == null) {
      storage.removeItem(key);
    } else {
      storage.setItem<Object>(key, value);
    }
  }

  static void write(String key, Object? value) {
    final storage = _storage;
    if (storage != null && _pending.isEmpty) {
      try {
        _apply(storage, key, value);
        _closeIfIdle();
        return;
      } catch (_) {
        // 本次修改进入待写队列。
      }
    }
    _pending.remove(key);
    _pending[key] = value;
    unawaited(ensureStorage());
  }
}

/// 存储格式与业务行隔离，未持久化固定方向的旧数据仍可打开。
typedef _TableCachedState = ({
  Iterable<String> order,
  Map<Object?, Object?> visibility,
  Map<Object?, Object?> widths,
  Map<Object?, Object?> fixed,
  Object? sortKey,
  Object? sortAscending,
});

String? _tableColumnToken(TableColumn column) {
  final key = column.key;
  if (key != null) return _tableValueToken('key', key);
  final field = column.prop;
  if (field != null && field.isNotEmpty) return 'field:$field';
  final title = column.title;
  return title == null ? null : _tableValueToken('title', title);
}

String? _tableValueToken(String kind, Object value) => switch (value) {
  String value => '$kind:s:$value',
  int value => '$kind:i:$value',
  double value when value.isFinite => '$kind:d:$value',
  bool value => '$kind:b:${value ? 1 : 0}',
  _ => null,
};
