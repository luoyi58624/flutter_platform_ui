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
class _TableCachedState {
  const _TableCachedState({
    required this.order,
    required this.visibility,
    required this.widths,
    this.fixed = const {},
    this.sortKey,
    this.sortAscending,
  });

  final List<String> order;
  final Map<String, bool> visibility;
  final Map<String, double> widths;

  /// 已固定列的固定方向快照：列 token → `left` / `right`；未固定的列不出现。
  final Map<String, TableColumnFixed> fixed;
  final String? sortKey;
  final bool? sortAscending;

  Map<String, Object?> toMap() => <String, Object?>{
    'schema': _tableCacheSchema,
    'order': order,
    'visibility': visibility,
    'widths': widths,
    'fixed': <String, String>{for (final entry in fixed.entries) entry.key: _tableFixedToken(entry.value)},
    'sortKey': sortKey,
    'sortAscending': sortAscending,
  };

  static _TableCachedState? tryParse(Object? raw) {
    if (raw is! Map || raw['schema'] != _tableCacheSchema) return null;
    final orderRaw = raw['order'];
    final visibilityRaw = raw['visibility'];
    final widthsRaw = raw['widths'];
    if (orderRaw is! List || visibilityRaw is! Map || widthsRaw is! Map) return null;
    final order = <String>[];
    for (final value in orderRaw) {
      if (value is String && !order.contains(value)) order.add(value);
    }
    final visibility = <String, bool>{};
    visibilityRaw.forEach((key, value) {
      if (key is String && value is bool) visibility[key] = value;
    });
    final widths = <String, double>{};
    widthsRaw.forEach((key, value) {
      if (key is String && value is num && value.isFinite && value > 0) {
        widths[key] = value.toDouble();
      }
    });
    // 版本兼容：旧负载没有 fixed 字段时按「全部未固定」处理，不能因为缺字段就当缓存损坏；
    // 字段存在但内容不合法时同样只忽略这一条，不影响顺序 / 显隐 / 列宽的恢复。
    final fixed = <String, TableColumnFixed>{};
    final fixedRaw = raw['fixed'];
    if (fixedRaw is Map) {
      fixedRaw.forEach((key, value) {
        final direction = _tableFixedFromToken(value);
        if (key is String && direction != null) fixed[key] = direction;
      });
    }
    final sortKey = raw['sortKey'];
    final sortAscending = raw['sortAscending'];
    return _TableCachedState(
      order: List<String>.unmodifiable(order),
      visibility: Map<String, bool>.unmodifiable(visibility),
      widths: Map<String, double>.unmodifiable(widths),
      fixed: Map<String, TableColumnFixed>.unmodifiable(fixed),
      sortKey: sortKey is String ? sortKey : null,
      sortAscending: sortAscending is bool ? sortAscending : null,
    );
  }
}

/// 固定方向的缓存取值（枚举名），与解析端 [_tableFixedFromToken] 成对。
String _tableFixedToken(TableColumnFixed value) => value.name;

/// 缓存取值 → 固定方向；不认识的值返回 null（该列按未固定处理）。
TableColumnFixed? _tableFixedFromToken(Object? value) =>
    value is String ? TableColumnFixed.values.asNameMap()[value] : null;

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
