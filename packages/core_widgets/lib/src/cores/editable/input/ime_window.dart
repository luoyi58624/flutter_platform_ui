import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../document/edit_buffer.dart';

/// 平台输入法单次同步的 UTF-16 码元预算。活动组字和不可分割字素优先保持完整。
const editableImeMaxCodeUnits = 16 * 1024;

/// 只读取编辑缓冲区来确定同步范围，不依赖视图、平台连接或已挂载的行。
extension ImeWindow on EditBuffer {
  static const _maxWindowLines = 32;

  /// 普通选区取相邻行，大选区仅同步活动端附近的上下文，不缩小实际选区。
  TextRange imeSelectionWindow() {
    final hasComposing = hasActiveImeComposition;
    var from = selection.start, to = selection.end;
    if (hasComposing) {
      from = math.min(from, composing.start);
      to = math.max(to, composing.end);
    }
    var first = math.max(0, lineAtOffset(from) - 1);
    var last = math.min(lineCount - 1, lineAtOffset(to) + 1);
    if (last - first + 1 > _maxWindowLines) {
      var requiredFirst = lineAtOffset(selection.extentOffset);
      var requiredLast = requiredFirst;
      if (hasComposing) {
        requiredFirst = math.min(requiredFirst, lineAtOffset(composing.start));
        requiredLast = math.max(requiredLast, lineAtOffset(composing.end));
      }
      final spare = math.max(0, _maxWindowLines - (requiredLast - requiredFirst + 1));
      first = math.max(first, requiredFirst - spare ~/ 2);
      last = math.min(last, requiredLast + spare - spare ~/ 2);
    }
    final lower = lineRange(first).start;
    var upper = lineRange(last).end;
    // 行尾停在换行符之前；CRLF 是一个字素，窗口不能把 \r 与 \n 分给两侧。
    if (upper > 0 && upper < length && getText(upper - 1, upper) == '\r') upper++;
    if (upper - lower <= editableImeMaxCodeUnits) return TextRange(start: lower, end: upper);

    var requiredStart = selection.extentOffset.clamp(lower, upper);
    var requiredEnd = requiredStart;
    if (hasComposing) {
      requiredStart = math.min(requiredStart, composing.start);
      requiredEnd = math.max(requiredEnd, composing.end);
    }
    final requiredLength = requiredEnd - requiredStart;
    // 活动 composing 和不可分割字素完整性优先，不能截断平台正在编辑的候选。
    if (requiredLength >= editableImeMaxCodeUnits) {
      return TextRange(start: _graphemeAt(requiredStart).start, end: _graphemeAt(requiredEnd).end);
    }
    final spare = editableImeMaxCodeUnits - requiredLength;
    var start = math.max(lower, requiredStart - spare ~/ 2);
    var end = math.min(upper, requiredEnd + spare - (requiredStart - start));
    start = math.max(lower, end - editableImeMaxCodeUnits);
    start = _graphemeAt(start).start;
    end = _graphemeAt(end).end;

    // 向外补齐字素后，按完整字素收回余量；不能从候选或光标所在字素中间切开。
    while (end - start > editableImeMaxCodeUnits) {
      final before = requiredStart - start;
      final after = end - requiredEnd;
      if (before >= after && before > 0) {
        final next = _graphemeAt(start + 1).end;
        if (next <= requiredStart) {
          start = next;
          continue;
        }
      }
      if (after > 0) {
        final previous = _graphemeAt(end - 1).start;
        if (previous >= requiredEnd) {
          end = previous;
          continue;
        }
      }
      if (before > 0) {
        final next = _graphemeAt(start + 1).end;
        if (next <= requiredStart) {
          start = next;
          continue;
        }
      }
      break;
    }
    return TextRange(start: start, end: end);
  }

  /// 先跨过一个 UTF-16 单元，若落在字素内部再补到同侧边界。与输入法共用分块查询。
  int adjacentCharacter(int offset, bool forward) =>
      forward ? _graphemeAt(offset + 1).end : _graphemeAt(offset - 1).start;

  /// 在边界附近分块查询字素，不能为了截取小窗口先读取整条超长逻辑行。
  /// 普通文本只读取几百个字符；跨块的组合字素或 RI 串才继续寻找确定边界。
  ({int start, int end}) _graphemeAt(int offset) {
    if (offset <= 0 || offset >= length) return (start: offset.clamp(0, length), end: offset.clamp(0, length));
    var beforeExtent = 256, afterExtent = 256;
    var start = math.max(0, offset - beforeExtent);
    var end = math.min(length, offset + afterExtent);
    while (true) {
      while (start > 0 && _boundaryDependsOnPrefix(start)) {
        beforeExtent *= 2;
        start = math.max(0, offset - beforeExtent);
      }
      while (end < length && _boundaryDependsOnPrefix(end)) {
        afterExtent *= 2;
        end = math.min(length, offset + afterExtent);
      }
      final text = getText(start, end);
      final boundary = CharacterBoundary(text);
      final local = offset - start;
      final leading = boundary.getLeadingTextBoundaryAt(local) ?? text.length;
      final trailing = boundary.getTrailingTextBoundaryAt(local - 1) ?? 0;
      // Unicode 仍由框架判定。即使预检查不认识某类扩展字符，触及查询块边缘
      // 的字素也必须继续补齐；倍增让超长单字素的累计读取保持线性。
      final extendBefore = leading == 0 && start > 0;
      final extendAfter = trailing == text.length && end < length;
      if (!extendBefore && !extendAfter) return (start: start + leading, end: start + trailing);
      if (extendBefore) {
        beforeExtent *= 2;
        start = math.max(0, offset - beforeExtent);
      }
      if (extendAfter) {
        afterExtent *= 2;
        end = math.min(length, offset + afterExtent);
      }
    }
  }

  bool _boundaryDependsOnPrefix(int offset) {
    final before = getText(math.max(0, offset - 2), offset);
    final after = getText(offset, math.min(length, offset + 2));
    final left = before.codeUnitAt(before.length - 1), right = after.codeUnitAt(0);
    if (left >= 0xd800 && left <= 0xdbff && right >= 0xdc00 && right <= 0xdfff) return true;
    final previous = before.runes.last, next = after.runes.first;
    if (previous == 0x0d && next == 0x0a) return true;
    if (_isPrepend(previous)) return true;
    // ASCII 不依赖左侧的组合/连接历史，可在重复的 a + combining mark 之间及时停下。
    if (next <= 0x7f) return false;
    if (next == 0x200c ||
        next == 0x200d ||
        next >= 0x1f3fb && next <= 0x1f3ff ||
        next >= 0xe0020 && next <= 0xe007f ||
        _unicodeMark.hasMatch(String.fromCharCode(next))) {
      return true;
    }
    if (previous == 0x200d || _unicodeMark.hasMatch(String.fromCharCode(previous))) return true;
    if (previous >= 0x1f1e6 && previous <= 0x1f1ff && next >= 0x1f1e6 && next <= 0x1f1ff) return true;
    final leftHangul = _hangulKind(previous), rightHangul = _hangulKind(next);
    return switch (leftHangul) {
      1 => rightHangul == 1 || rightHangul == 2 || rightHangul == 4 || rightHangul == 5,
      2 || 4 => rightHangul == 2 || rightHangul == 3,
      3 || 5 => rightHangul == 3,
      _ => false,
    };
  }

  // Prepend、Hangul 和区域指示符的上下文可能跨过查询块，交给 CharacterBoundary
  // 分词前先补足这些前缀；这里仅决定是否继续读取，不自行替代 Unicode 分词规则。
  static bool _isPrepend(int rune) =>
      rune >= 0x0600 && rune <= 0x0605 ||
      rune == 0x06dd ||
      rune == 0x070f ||
      rune >= 0x0890 && rune <= 0x0891 ||
      rune == 0x08e2 ||
      rune == 0x0d4e ||
      rune == 0x110bd ||
      rune == 0x110cd ||
      rune >= 0x111c2 && rune <= 0x111c3 ||
      rune == 0x1193f ||
      rune == 0x11941 ||
      rune == 0x11a3a ||
      rune >= 0x11a84 && rune <= 0x11a89 ||
      rune == 0x11d46 ||
      rune == 0x11f02 ||
      rune >= 0x13430 && rune <= 0x1343f;

  static int _hangulKind(int rune) {
    if (rune >= 0x1100 && rune <= 0x115f || rune >= 0xa960 && rune <= 0xa97c) return 1;
    if (rune >= 0x1160 && rune <= 0x11a7 || rune >= 0xd7b0 && rune <= 0xd7c6) return 2;
    if (rune >= 0x11a8 && rune <= 0x11ff || rune >= 0xd7cb && rune <= 0xd7fb) return 3;
    if (rune >= 0xac00 && rune <= 0xd7a3) return (rune - 0xac00) % 28 == 0 ? 4 : 5;
    return 0;
  }

  static final _unicodeMark = RegExp(r'^\p{M}$', unicode: true);
}
