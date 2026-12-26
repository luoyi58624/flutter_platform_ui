import 'dart:math' as math;
import 'dart:typed_data';

// 示例自带的分段文档实现，只依赖 material2_ui 公开的 EditableDocument 接口。

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 分段树文档，供大文本编辑器使用。
///
/// 节点只引用原文或追加页的一段，子树记录 UTF-16 长度和换行数。
/// 分裂和连接只改变边界片段与树路径，编辑文首时也无需平移后续行的偏移。
///
/// 从整串构建时不切分、不逐段插入：一次线性扫描记下全部换行偏移，整串作为唯一的片段，
/// 树只有一个节点；同时把这串留作全文缓存，首次编辑前读取 [text] 不拼接。
/// 片段只在编辑时按需分裂，行查询在片段内是对换行表的二分，与树里有多少片段无关。
final class SegmentDocument extends EditableDocument {
  /// 以 [text] 为初始正文，代价是一次扫描换行符，不复制正文。
  SegmentDocument(String text) {
    _reset(text);
  }

  _SegmentNode? _root;
  _AppendBuffer? _append;
  String? _snapshot;
  int _random = 0x9e3779b9;
  int _debugReplaceCount = 0;

  /// 局部替换（插入、删除）的次数，只在断言开启时累加；构建与整篇替换不计入。
  @visibleForTesting
  int get debugReplaceCount => _debugReplaceCount;

  /// 分段树的节点数：空文档为 0，从整串构建后为 1。
  @visibleForTesting
  int get debugNodeCount => _countNodes(_root);

  /// 是否持有全文缓存：构建后持有，局部替换后丢弃，读取 [text] 时重新拼接。
  @visibleForTesting
  bool get debugHasSnapshot => _snapshot != null;

  static int _countNodes(_SegmentNode? node) => node == null ? 0 : 1 + _countNodes(node.left) + _countNodes(node.right);

  @override
  int get length => _snapshot?.length ?? _root?.length ?? 0;

  @override
  int get breakCount => _root?.breakCount ?? 0;

  @override
  String get text => _snapshot ??= slice(0, length);

  @override
  int offsetOfBreak(int index) {
    var node = _root!;
    var offset = 0;
    while (true) {
      final left = node.left;
      final leftBreaks = left?.breakCount ?? 0;
      if (index < leftBreaks) {
        node = left!;
        continue;
      }
      index -= leftBreaks;
      offset += left?.length ?? 0;
      final piece = node.piece;
      if (index < piece.breakCount) return offset + piece.source.breaks[piece.firstBreak + index] - piece.start;
      index -= piece.breakCount;
      offset += piece.length;
      node = node.right!;
    }
  }

  @override
  int breaksBefore(int offset) {
    if (offset <= 0) return 0;
    if (offset >= length) return breakCount;
    var node = _root!;
    var count = 0;
    while (true) {
      final left = node.left;
      final leftLength = left?.length ?? 0;
      if (offset < leftLength) {
        node = left!;
        continue;
      }
      offset -= leftLength;
      count += left?.breakCount ?? 0;
      final piece = node.piece;
      if (offset <= piece.length) return count + piece.breaksBefore(offset);
      offset -= piece.length;
      count += piece.breakCount;
      node = node.right!;
    }
  }

  @override
  String slice(int start, int end) {
    RangeError.checkValidRange(start, end, length);
    if (start == end) return '';
    final snapshot = _snapshot;
    if (snapshot != null) return snapshot.substring(start, end);
    // 按行读取大多落在单一片段，只有跨片段才创建 StringBuffer。
    var node = _root!;
    while (true) {
      final leftLength = node.left?.length ?? 0;
      if (end <= leftLength) {
        node = node.left!;
        continue;
      }
      final pieceEnd = leftLength + node.piece.length;
      if (start >= pieceEnd) {
        start -= pieceEnd;
        end -= pieceEnd;
        node = node.right!;
        continue;
      }
      if (start >= leftLength && end <= pieceEnd) {
        return node.piece.slice(start - leftLength, end - leftLength);
      }
      final output = StringBuffer();
      _write(node, start, end, output);
      return output.toString();
    }
  }

  @override
  void writeTo(StringSink sink) {
    final snapshot = _snapshot;
    if (snapshot != null) {
      sink.write(snapshot);
      return;
    }
    _writeAll(_root, sink);
  }

  static void _writeAll(_SegmentNode? node, StringSink sink) {
    if (node == null) return;
    _writeAll(node.left, sink);
    sink.write(node.piece.slice(0, node.piece.length));
    _writeAll(node.right, sink);
  }

  static void _write(_SegmentNode? node, int start, int end, StringSink output) {
    if (node == null || start >= end) return;
    final leftLength = node.left?.length ?? 0;
    if (start < leftLength) _write(node.left, start, math.min(end, leftLength), output);
    final localStart = math.max(0, start - leftLength);
    final localEnd = math.min(node.piece.length, end - leftLength);
    if (localStart < localEnd) output.write(node.piece.slice(localStart, localEnd));
    final pieceEnd = leftLength + node.piece.length;
    if (end > pieceEnd) _write(node.right, math.max(0, start - pieceEnd), end - pieceEnd, output);
  }

  @override
  int replace(int start, int end, String text, {required int firstLine, required int lastLine}) {
    if (start == 0 && end == length) {
      // 全文替换后立即释放旧树与追加页，之后读取可直接复用调用方传入的字符串。
      _reset(text);
      return breakCount;
    }
    assert(() {
      _debugReplaceCount++;
      return true;
    }());
    _snapshot = null;
    final (before, suffix) = _split(_root, start);
    final (_, after) = _split(suffix, end - start);
    final inserted = text.isEmpty ? null : _newPiece(text);
    _root = _concat(_concat(before, inserted == null ? null : _node(inserted)), after);
    return inserted?.breakCount ?? 0;
  }

  void _reset(String text) {
    _append = null;
    _snapshot = text;
    _root = text.isEmpty ? null : _node(_SegmentPiece(_StringBuffer(text), 0, text.length));
  }

  _SegmentPiece _newPiece(String text) {
    if (text.length > _AppendBuffer.capacity) return _SegmentPiece(_StringBuffer(text), 0, text.length);
    var page = _append;
    if (page == null || page.length + text.length > _AppendBuffer.capacity) page = _append = _AppendBuffer();
    final start = page.append(text);
    return _SegmentPiece(page, start, text.length);
  }

  (_SegmentNode?, _SegmentNode?) _split(_SegmentNode? root, int offset) {
    if (root == null || offset == 0) return (null, root);
    if (offset == root.length) return (root, null);
    final leftLength = root.left?.length ?? 0;
    final piece = root.piece;
    final pieceEnd = leftLength + piece.length;
    if (offset <= leftLength) {
      final (before, rest) = _split(root.left, offset);
      root.setLeft(null);
      // 片段内部裂成的新节点有独立优先级，重新连接以保持树的堆序。
      return (before, _merge(rest, root));
    }
    if (offset >= pieceEnd) {
      final (rest, after) = _split(root.right, offset - pieceEnd);
      root.setRight(null);
      return (_merge(root, rest), after);
    }
    final cut = offset - leftLength;
    final a = _node(_SegmentPiece(piece.source, piece.start, cut));
    final b = _node(_SegmentPiece(piece.source, piece.start + cut, piece.length - cut));
    return (_merge(root.left, a), _merge(b, root.right));
  }

  _SegmentNode? _concat(_SegmentNode? left, _SegmentNode? right) {
    if (left == null) return right;
    if (right == null) return left;
    _SegmentNode last = left;
    while (last.right != null) {
      last = last.right!;
    }
    _SegmentNode first = right;
    while (first.left != null) {
      first = first.left!;
    }
    final a = last.piece, b = first.piece;
    // 连续键入通常追加到同一页，接壤的引用直接合并，避免每个字符都占一个节点。
    if (!identical(a.source, b.source) || a.start + a.length != b.start) return _merge(left, right);
    final (before, _) = _split(left, left.length - a.length);
    final (_, after) = _split(right, b.length);
    return _merge(_merge(before, _node(_SegmentPiece(a.source, a.start, a.length + b.length))), after);
  }

  static _SegmentNode? _merge(_SegmentNode? left, _SegmentNode? right) {
    if (left == null) return right;
    if (right == null) return left;
    if (left.priority < right.priority) {
      left.setRight(_merge(left.right, right));
      return left;
    }
    right.setLeft(_merge(left, right.left));
    return right;
  }

  _SegmentNode _node(_SegmentPiece piece) {
    var value = _random;
    value ^= (value << 13) & 0xffffffff;
    value ^= value >>> 17;
    _random = (value ^ (value << 5)) & 0xffffffff;
    return _SegmentNode(piece, _random);
  }
}

final class _SegmentNode {
  _SegmentNode(this.piece, this.priority) : length = piece.length, breakCount = piece.breakCount;

  final _SegmentPiece piece;
  final int priority;
  _SegmentNode? left, right;
  int length, breakCount;

  void setLeft(_SegmentNode? value) {
    left = value;
    _refresh();
  }

  void setRight(_SegmentNode? value) {
    right = value;
    _refresh();
  }

  void _refresh() {
    length = (left?.length ?? 0) + piece.length + (right?.length ?? 0);
    breakCount = (left?.breakCount ?? 0) + piece.breakCount + (right?.breakCount ?? 0);
  }
}

final class _SegmentPiece {
  _SegmentPiece(this.source, this.start, this.length)
    : firstBreak = _lowerBound(source.breaks, start),
      endBreak = _lowerBound(source.breaks, start + length);

  final _PieceBuffer source;
  final int start, length, firstBreak, endBreak;

  int get breakCount => endBreak - firstBreak;

  int breaksBefore(int offset) => _lowerBound(source.breaks, start + offset, firstBreak, endBreak) - firstBreak;

  String slice(int from, int to) => source.slice(start + from, start + to);
}

abstract class _PieceBuffer {
  _PieceBuffer(this.breaks);

  final List<int> breaks;
  String slice(int from, int to);
}

final class _StringBuffer extends _PieceBuffer {
  _StringBuffer(this.text) : super(_breakOffsets(text));

  final String text;

  @override
  String slice(int from, int to) => text.substring(from, to);
}

// 固定大小的页不会重分配已引用的正文。删除后，没有活动引用的旧页可由 GC 回收。
final class _AppendBuffer extends _PieceBuffer {
  _AppendBuffer() : super(<int>[]);

  static const capacity = 4096;
  final _units = Uint16List(capacity);
  int length = 0;

  int append(String text) {
    final start = length;
    for (var index = 0; index < text.length; index++) {
      final unit = text.codeUnitAt(index);
      if (unit == 0x0a) breaks.add(length);
      _units[length++] = unit;
    }
    return start;
  }

  @override
  String slice(int from, int to) => String.fromCharCodes(_units, from, to);
}

// [text] 中每个换行符的偏移，加上 [base]。
List<int> _breakOffsets(String text, [int base = 0]) {
  final result = <int>[];
  for (var index = text.indexOf('\n'); index >= 0; index = text.indexOf('\n', index + 1)) {
    result.add(base + index);
  }
  return result;
}

// 有序表里第一个不小于 [target] 的下标。
int _lowerBound(List<int> values, int target, [int low = 0, int? end]) {
  var high = end ?? values.length;
  while (low < high) {
    final middle = (low + high) >> 1;
    if (values[middle] < target) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}
