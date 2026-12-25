part of 'vars_dependents.dart';

/// 一个宿主内的反向退订信息。常用的前 30 个活跃键只占一个跨平台安全的掩码。
/// 超出之后仍按真实键建桶，离散表中每人只读一个高位键时也不分配 Set。
final class _VarReader {
  _VarReader(this.element, this.id);

  final Element element;
  int id;
  int mask = 0;
  Object? overflow; // null / VarBucket / Set<VarBucket>，不与用户的 Object 键混用。

  /// 已经登记过的键不能重复计入桶的读者数。
  bool add(VarBucket bucket) {
    final bit = bucket.bit;
    if (bit != 0) {
      if (mask & bit != 0) return false;
      mask |= bit;
      return true;
    }
    final old = overflow;
    if (old == null) {
      overflow = bucket;
    } else if (old is VarBucket) {
      if (identical(old, bucket)) return false;
      overflow = HashSet<VarBucket>()
        ..add(old)
        ..add(bucket);
    } else {
      return (old as Set<VarBucket>).add(bucket);
    }
    return true;
  }
}

/// 多读者宿主的双向索引。槽号只在该宿主内有效；从不把它传给帧后回调。
final class _VarIndex {
  var _readers = <Element, _VarReader>{};
  var _slots = <_VarReader?>[];
  var _free = <int>[];
  var _byKey = <Object, VarBucket>{};
  final _byBit = List<VarBucket?>.filled(30, null);
  int _freeBits = 0x3fffffff;

  bool get isEmpty => _readers.isEmpty;

  /// 第二位读者出现时迁入原有读者，它已向 scope 登记过退订关系。
  void attach(Element element) {
    final id = _free.isEmpty ? _slots.length : _free.removeLast();
    final reader = _readers[element] = _VarReader(element, id);
    if (id == _slots.length) {
      _slots.add(reader);
    } else {
      _slots[id] = reader;
    }
  }

  void register(Element element, Object key, VarsBuildDependents source, [InheritedElement? scope]) {
    var reader = _readers[element];
    if (reader == null) {
      StyleDependencyScope.dependOnBuildSource(element, source, scope);
      attach(element);
      reader = _readers[element]!;
    }
    final bucket = _byKey[key] ?? _createBucket(key);
    if (reader.add(bucket)) bucket.add(reader.id, _slots.length);
  }

  VarBucket _createBucket(Object key) {
    final bit = _freeBits & -_freeBits;
    final bucket = _byKey[key] = VarBucket(key, bit);
    if (bit != 0) {
      _byBit[bit.bitLength - 1] = bucket;
      _freeBits ^= bit;
    }
    return bucket;
  }

  /// 完成退订后才允许复用槽号。尚未派发的旧快照会检查槽内对象身份。
  void remove(Element element) {
    final reader = _readers.remove(element);
    if (reader == null) return;
    clear(reader);
    _slots[reader.id] = null;
    _free.add(reader.id);
    if (_slots.length >= 128 && _readers.length * 4 <= _slots.length) _compact();
  }

  /// 大列表退场后保留少量常驻读者，不应永久占用峰值槽表。按 1/4 水位摊销迁移；
  /// 只重排编号，读者对象及按 Element 挂起的基线均保持不变。
  void _compact() {
    _slots = List<_VarReader?>.of(_readers.values);
    _free = [];
    _readers = {for (final reader in _readers.values) reader.element: reader};
    _byKey = {for (final bucket in _byKey.values) bucket.key: bucket..reset()};
    for (var id = 0; id < _slots.length; id++) {
      final reader = _slots[id]!..id = id;
      _visit(reader, (bucket) => bucket.add(id, _slots.length));
    }
  }

  /// 只清本源的读取足迹，保留槽和 scope 登记供下一次构建使用。
  void clear(_VarReader reader) {
    _visit(reader, (bucket) => _unlink(bucket, reader.id));
    reader.mask = 0;
    reader.overflow = null;
  }

  /// 枚举一位读者在本宿主的订阅，不需要扫描无关桶。
  void _visit(_VarReader reader, void Function(VarBucket) visit) {
    var mask = reader.mask;
    while (mask != 0) {
      final bit = mask & -mask;
      visit(_byBit[bit.bitLength - 1]!);
      mask ^= bit;
    }
    final extra = reader.overflow;
    if (extra is VarBucket) {
      visit(extra);
    } else if (extra is Set<VarBucket>) {
      for (final bucket in extra) {
        visit(bucket);
      }
    }
  }

  void _unlink(VarBucket bucket, int id) {
    bucket.remove(id);
    if (!bucket.isEmpty) return;
    _byKey.remove(bucket.key);
    if (bucket.bit != 0) {
      _byBit[bucket.bit.bitLength - 1] = null;
      _freeBits |= bucket.bit;
    }
  }

  /// 只有跨构建域延期时才枚举读者的键、复制旧值（含缺失键）。
  Map<Object, Object?> snapshot(_VarReader reader, Map<Object, Object> previous) {
    final values = <Object, Object?>{};
    _visit(reader, (bucket) => values[bucket.key] = previous[bucket.key]);
    return values;
  }

  /// 一次比较每个活跃键，按块合并变化桶；只枚举被置位的读者。
  /// 收集与派发分开，因为 markNeedsBuild 前的退订会修改桶、回收键编号。
  void notify(Map<Object, Object> previous, Map<Object, Object> next, VarsBuildDependents source) {
    VarBucket? first;
    _VarHits? hits;
    for (final bucket in _byKey.values) {
      final key = bucket.key;
      if ($ElGenUtil.typedValueEquals(previous[key], next[key])) continue;
      if (bucket.count == _readers.length) {
        first = bucket;
        break;
      }
      if (first == null) {
        first = bucket;
      } else {
        if (hits == null) {
          hits = _VarHits(_slots.length);
          first.visitWords(hits.add);
        }
        bucket.visitWords(hits.add);
      }
    }
    if (first == null) return;
    final readers = first.count == _readers.length ? _readers.values.toList(growable: false) : _collect(first, hits);
    // 所有人都需要立即重建时，整批丢弃旧桶而不是逐条解除 N × K 条关系。
    // 有延期基线或跨域读者时仍逐一判定，不能提前清空未通知者的订阅。
    final bulk =
        readers.length == _readers.length &&
        source._pending == null &&
        readers.every((r) => r.element.mounted && BuildDependencyPhase.canMarkDependent(r.element));
    if (bulk) {
      _byKey.clear();
      _byBit.fillRange(0, _byBit.length, null);
      _freeBits = 0x3fffffff;
      for (final reader in readers) {
        reader.mask = 0;
        reader.overflow = null;
      }
    }
    for (final reader in readers) {
      if (!identical(source._index, this)) return;
      if (reader.id >= _slots.length || !identical(_slots[reader.id], reader)) continue;
      if (bulk) {
        reader.element.markNeedsBuild();
      } else {
        source._dispatch(reader.element, previous, reader);
      }
    }
  }

  /// 仅一个键变化时直接收集，不为稀疏命中分配全尺寸临时位图。
  List<_VarReader> _collect(VarBucket first, _VarHits? hits) {
    final readers = <_VarReader>[];
    void collect(int index, int word) {
      while (word != 0) {
        final bit = (word & -word).toUnsigned(32).bitLength - 1;
        readers.add(_slots[(index << 5) + bit]!);
        word &= word - 1;
      }
    }

    if (hits == null) {
      first.visitWords(collect);
    } else {
      for (final index in hits.touched) {
        collect(index, hits.words[index]);
      }
    }
    return readers;
  }
}

/// 仅在命中时创建；小范围变化不扫描未命中的块。按提交去重，不能按帧时间戳去重。
final class _VarHits {
  _VarHits(int capacity) : words = Uint32List((capacity + 31) >> 5);
  final Uint32List words;
  final touched = <int>[];

  void add(int index, int word) {
    if (words[index] == 0) touched.add(index);
    words[index] |= word;
  }
}
