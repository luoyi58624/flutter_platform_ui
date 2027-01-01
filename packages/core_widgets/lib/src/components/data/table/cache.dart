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

  static Object? read(String key) {
    if (_pending.containsKey(key)) return _pending[key];
    try {
      return _storage?.getItem<Object?>(key);
    } catch (_) {
      return null;
    }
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

  static void remove(String key) => write(key, null);
}

@immutable
class const _TableCachedState({
  required final List<String> order,
  required final Map<String, bool> visibility,
  required final Map<String, double> widths,

  /// 已固定列的固定方向快照：列 token → `left` / `right`；未固定的列不出现。
  final Map<String, TableColumnFixed> fixed = const {},
  final String? sortKey,
  final bool? sortAscending,
}) {
  Map<String, Object?> toMap() => <String, Object?>{
    'schema': _tableCacheSchema,
    'order': order,
    'visibility': visibility,
    'widths': widths,
    'fixed': <String, String>{for (final entry in fixed.entries) entry.key: entry.value.name},
    'sortKey': sortKey,
    'sortAscending': sortAscending,
  };

  static _TableCachedState? tryParse(Object? raw) {
    if (raw is! Map || raw['schema'] != _tableCacheSchema) return null;
    final orderRaw = raw['order'];
    final visibilityRaw = raw['visibility'];
    final widthsRaw = raw['widths'];
    if (orderRaw is! List || visibilityRaw is! Map || widthsRaw is! Map) return null;
    // 未提供 fixed 的旧负载仍可恢复，其余字段逐项过滤无效值。
    final fixed = raw['fixed'];
    final directions = TableColumnFixed.values.asNameMap();
    final sortKey = raw['sortKey'];
    final sortAscending = raw['sortAscending'];
    return _TableCachedState(
      order: orderRaw.whereType<String>().toSet().toList(),
      visibility: {
        for (final entry in visibilityRaw.entries)
          if (entry case MapEntry(key: String key, value: bool value)) key: value,
      },
      widths: {
        for (final entry in widthsRaw.entries)
          if (entry case MapEntry(key: String key, value: num value) when value.isFinite && value > 0)
            key: value.toDouble(),
      },
      fixed: {
        if (fixed is Map)
          for (final entry in fixed.entries)
            if (entry.key is String && directions[entry.value] != null) entry.key as String: directions[entry.value]!,
      },
      sortKey: sortKey is String ? sortKey : null,
      sortAscending: sortAscending is bool ? sortAscending : null,
    );
  }
}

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
