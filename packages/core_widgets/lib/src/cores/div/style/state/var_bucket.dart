import 'dart:typed_data';

import 'package:flutter/foundation.dart' show internal;

/// 一个有效变量键的读者集合。槽号由当前宿主分配，不跨宿主共享。
///
/// 单读者直接存 int；小集合打包为短数组；再大时按槽号跨度选非零块表或连续位图。
/// 只有读者真正注册此键才会建桶，空桶由宿主移除。
@internal
final class VarBucket {
  VarBucket(this.key, this.bit);

  /// 原始 Map 键，不限制键的类型。
  final Object key;

  /// 宿主反向索引分配的单个位；0 代表走额外键集合，不限制不同键的数量。
  final int bit;

  // 提升与回落阈值留出间隔，避免窗口滑动时反复转换。
  static const _smallLimit = 8;
  int _count = 0;
  Object? _ids;

  /// 是否已无读者。
  bool get isEmpty => _count == 0;

  /// 只有所有读者都订阅了同一变化键时，才可直接取全量快照。
  int get count => _count;

  /// 宿主压缩槽号时丢弃旧的成员编号，保留键与反向掩码。
  void reset() {
    _count = 0;
    _ids = null;
  }

  /// 登记由读者侧去重后的槽号。capacity 是当前已分配槽位的上界。
  void add(int id, int capacity) {
    assert(id >= 0 && id < capacity);
    final ids = _ids;
    _count++;
    if (ids == null) {
      _ids = id;
    } else if (ids is int) {
      _ids = <int>[ids, id];
    } else if (ids is Uint32List) {
      final block = id >> 5;
      if (block >= ids.length) {
        // 一个很远的新槽不能迫使小桶分配整段空白位图。
        if (block >= _count * 2) {
          _toSparse();
          _putSparse(_ids as Map<int, int>, id);
          return;
        }
        final grown = Uint32List(1 << block.bitLength)..setAll(0, ids);
        grown[block] = 1 << (id & 31);
        _ids = grown;
      } else {
        ids[block] |= 1 << (id & 31);
      }
    } else if (ids is List<int>) {
      ids.add(id);
      if (_count > _smallLimit) {
        final blocks = (capacity + 31) >> 5;
        if (blocks <= _count) {
          _toDense(blocks);
        } else {
          _toSparse();
        }
      }
    } else {
      _putSparse(ids as Map<int, int>, id);
      final blocks = (capacity + 31) >> 5;
      if (blocks <= _count) _toDense(blocks);
    }
  }

  /// 移除已登记的槽号。只有最终脱离这个桶时才能回收编号。
  void remove(int id) {
    final ids = _ids;
    assert(_count > 0);
    if (--_count == 0) {
      _ids = null;
    } else if (ids is Uint32List) {
      ids[id >> 5] &= ~(1 << (id & 31));
      if (_count <= _smallLimit ~/ 2) {
        _toSmall();
      } else if (ids.length > _count * 4) {
        _toSparse();
      }
    } else if (ids is List<int>) {
      ids.remove(id);
      if (ids.length == 1) _ids = ids.first;
    } else {
      final sparse = ids as Map<int, int>;
      final block = id >> 5;
      final remaining = sparse[block]! & ~(1 << (id & 31));
      if (remaining == 0) {
        sparse.remove(block);
      } else {
        sparse[block] = remaining;
      }
      if (_count <= _smallLimit ~/ 2) _toSmall();
    }
  }

  /// 枚举非空 32 位块；短数组可以重复返回同一块，接收方按位或合并。
  void visitWords(void Function(int index, int word) visit) {
    final ids = _ids;
    if (ids is int) {
      visit(ids >> 5, 1 << (ids & 31));
    } else if (ids is Uint32List) {
      for (var i = 0; i < ids.length; i++) {
        final word = ids[i];
        if (word != 0) visit(i, word);
      }
    } else if (ids is List<int>) {
      for (final id in ids) {
        visit(id >> 5, 1 << (id & 31));
      }
    } else if (ids is Map<int, int>) {
      ids.forEach(visit);
    }
  }

  static void _putSparse(Map<int, int> blocks, int id) {
    final block = id >> 5;
    blocks[block] = (blocks[block] ?? 0) | (1 << (id & 31));
  }

  void _toDense(int blocks) {
    final words = Uint32List(blocks);
    visitWords((index, word) => words[index] |= word);
    _ids = words;
  }

  void _toSparse() {
    final blocks = <int, int>{};
    visitWords((index, word) => blocks[index] = (blocks[index] ?? 0) | word);
    _ids = blocks;
  }

  void _toSmall() {
    final ids = <int>[];
    visitWords((index, word) {
      while (word != 0) {
        ids.add((index << 5) + (word & -word).toUnsigned(32).bitLength - 1);
        word &= word - 1;
      }
    });
    _ids = ids;
  }
}
