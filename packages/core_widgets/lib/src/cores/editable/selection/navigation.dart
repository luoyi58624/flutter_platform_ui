import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../document/edit_buffer.dart';
import '../rendering/line.dart';

/// 编辑器的内容定位与文本导航，供本地选择、文档投影和键盘操作共同使用。
///
/// 只查询正文与行布局，不持有交互会话，也不管理滚动、句柄或选区绘制。
final class EditableSelectionNavigation {
  /// 绑定当前编辑器的正文与排版来源。
  const EditableSelectionNavigation(this.scope, {this.pendingInlineRanges});

  /// 当前正文与已挂载行。
  final EditableScope scope;

  /// 同一帧内上一轮真实排版的行内范围，已按后续原文编辑平移。
  final List<TextRange>? pendingInlineRanges;

  EditBuffer get _buffer => scope.buffer;

  TextRange? _inlineRangeAt(int offset, {int? line}) {
    if (scope.config.inlineRules.isEmpty || offset < 0 || offset >= _buffer.length) return null;
    if (pendingInlineRanges case final pending?) {
      for (final range in pending) {
        if (offset < range.start || offset >= range.end) continue;
        final composing = _buffer.composing;
        if (_buffer.hasActiveImeComposition && range.start < composing.end && composing.start < range.end) return null;
        return range;
      }
      return null;
    }
    final row = scope.lines[line ?? _buffer.lineAtOffset(offset)];
    if (row == null || !row.laidOut) return null;
    final layout = row.lineLayout;
    final projection = layout.inlineProjection;
    if (projection == null) return null;
    final local = offset - layout.start;
    for (final range in projection.ranges) {
      if (range.start > local) break;
      if (local < range.end) return TextRange(start: layout.start + range.start, end: layout.start + range.end);
    }
    return null;
  }

  /// 已渲染的标记作为整体编辑。跨过标记边界的区间已经包含原文，无需再次扩展。
  TextRange expandInlineRange(TextRange range) {
    if (scope.config.inlineRules.isEmpty || !range.isValid || range.isCollapsed) return range;
    final start = _inlineRangeAt(range.start)?.start ?? range.start;
    final end = _inlineRangeAt(range.end - 1)?.end ?? range.end;
    return start == range.start && end == range.end ? range : TextRange(start: start, end: end);
  }

  /// 选区按原文保留方向，光标落在标记内时吸附至最近的边界。
  TextSelection alignInlineSelection(TextSelection selection, {int? previousOffset}) {
    if (scope.config.inlineRules.isEmpty || !selection.isValid) return selection;
    if (!selection.isCollapsed) {
      final range = expandInlineRange(selection);
      if (identical(range, selection)) return selection;
      final forward = selection.baseOffset <= selection.extentOffset;
      return selection.copyWith(
        baseOffset: forward ? range.start : range.end,
        extentOffset: forward ? range.end : range.start,
      );
    }
    final offset = selection.extentOffset;
    final range = _inlineRangeAt(offset);
    if (range == null || offset == range.start) return selection;
    final before = offset - range.start, after = range.end - offset;
    final leading = switch (previousOffset) {
      int value when value == range.start => false,
      int value when value == range.end => true,
      _ => before < after || before == after && selection.affinity == TextAffinity.upstream,
    };
    final boundary = leading ? range.start : range.end;
    return selection.copyWith(
      baseOffset: boundary,
      extentOffset: boundary,
      affinity: leading ? TextAffinity.downstream : TextAffinity.upstream,
    );
  }

  /// 返回位置所在的词范围；掩码内容沿用编辑器的整行选词规则。
  TextRange wordRange(TextPosition position) {
    final layout = scope.layoutOf(_buffer.lineAtOffset(position.offset));
    final start = layout.start;
    final range = layout.wordAt(
      TextPosition(offset: position.offset - start, affinity: position.affinity),
      obscured: scope.config.obscuringCharacter != null,
    );
    return TextRange(start: start + range.start, end: start + range.end);
  }

  /// 返回位置所在的逻辑行，可包含末尾换行符。
  TextRange logicalLineRange(TextPosition position, {bool includeNewline = false}) {
    final range = _buffer.lineRange(_buffer.lineAtOffset(position.offset));
    return includeNewline ? TextRange(start: range.start, end: math.min(range.end + 1, _buffer.length)) : range;
  }

  // 按字和按词都把只读末尾当作一个整体，跨越它只改变光标亲和性。
  TextPosition? _acrossTrailing(TextPosition position, bool forward) {
    if (position.offset == _buffer.length &&
        scope.trailingText.isNotEmpty &&
        (forward || position.affinity == TextAffinity.upstream)) {
      return TextPosition(offset: position.offset, affinity: forward ? TextAffinity.upstream : TextAffinity.downstream);
    }
    return null;
  }

  /// 前后移动一个完整字素，跨行时同时跨过换行。
  TextPosition character(TextPosition position, bool forward) {
    if (_acrossTrailing(position, forward) case final edge?) return edge;
    final offset = position.offset.clamp(0, _buffer.length);
    if (forward ? offset == _buffer.length : offset == 0) {
      return offset == position.offset ? position : TextPosition(offset: offset);
    }
    final beside = forward ? offset : offset - 1;
    final line = _buffer.lineAtOffset(beside);
    if (_inlineRangeAt(beside, line: line) case final inline?) {
      return TextPosition(
        offset: forward ? inline.end : inline.start,
        affinity: forward ? TextAffinity.upstream : TextAffinity.downstream,
      );
    }
    final range = _buffer.lineRange(line);
    // 把行尾 LF 一起交给 Unicode 分段，程序写入的 CRLF 仍算一个字素。
    final end = math.min(range.end + 1, _buffer.length);
    final boundary = CharacterBoundary(_buffer.getText(range.start, end));
    final local = offset - range.start;
    final next = forward
        ? boundary.getTrailingTextBoundaryAt(local) ?? end - range.start
        : boundary.getLeadingTextBoundaryAt(local - 1) ?? 0;
    final target = range.start + next;
    return target == position.offset ? position : TextPosition(offset: target);
  }

  /// 按词导航并跳过空白和标点，区别于直接选中当前位置的词。
  TextPosition word(TextPosition position, bool forward) {
    if (_acrossTrailing(position, forward) case final edge?) return edge;
    final offset = position.offset;
    final layout = scope.layoutOf(_buffer.lineAtOffset(offset));
    final local = offset - layout.start, length = layout.text.length;
    if (forward ? local >= length : local <= 0) return character(position, forward);
    if (scope.config.obscuringCharacter != null) {
      return TextPosition(offset: layout.start + (forward ? length : 0));
    }
    final projection = layout.inlineProjection;
    final layoutOffset = projection?.toLayout(local, affinity: position.affinity) ?? local;
    final layoutLength = projection?.toLayout(length) ?? length;
    final boundary = layout.painter.wordBoundaries.moveByWordBoundary;
    final target = forward
        ? boundary.getTrailingTextBoundaryAt(layoutOffset) ?? layoutLength
        : boundary.getLeadingTextBoundaryAt(layoutOffset - 1) ?? 0;
    final source = projection?.toSource(target) ?? target;
    return TextPosition(offset: layout.start + source.clamp(0, length));
  }

  /// 移到折行后的视觉行首尾，行尾保留上游亲和性。
  TextPosition visualLine(TextPosition position, bool forward) {
    final layout = scope.layoutOf(_buffer.lineAtOffset(position.offset));
    final length = layout.text.length;
    final local = TextPosition(offset: position.offset - layout.start, affinity: position.affinity);
    final range = layout.visualLineAt(local);
    if (!forward) return TextPosition(offset: layout.start + range.start.clamp(0, length));
    final end = range.end.clamp(0, length);
    return TextPosition(
      offset: layout.start + end,
      affinity: end < length || scope.trailingText.isNotEmpty ? TextAffinity.upstream : TextAffinity.downstream,
    );
  }

  /// 移到逻辑行首尾，不跨过行尾换行符。
  TextPosition paragraph(TextPosition position, bool forward) {
    final range = logicalLineRange(position);
    return TextPosition(offset: forward ? range.end : range.start);
  }

  /// 移到全文起点或终点。
  TextPosition document(TextPosition position, bool forward) => TextPosition(
    offset: forward ? _buffer.length : 0,
    affinity: forward && scope.trailingText.isNotEmpty ? TextAffinity.upstream : TextAffinity.downstream,
  );

  /// 沿相对行对齐锚点的横坐标移到相邻视觉行，必要时跨越逻辑行。
  TextPosition vertical(TextPosition position, bool down, double x) {
    final line = _buffer.lineAtOffset(position.offset);
    final layout = scope.layoutOf(line);
    final start = layout.start;
    final inside = layout.vertical(
      TextPosition(offset: position.offset - start, affinity: position.affinity),
      down: down,
      x: x + scope.config.lineAnchor * layout.painter.width,
    );
    if (inside != null) return TextPosition(offset: start + inside.offset, affinity: inside.affinity);
    final target = line + (down ? 1 : -1);
    if (target < 0) return const TextPosition(offset: 0);
    if (target >= _buffer.lineCount) return TextPosition(offset: _buffer.length);
    final adjacent = scope.layoutOf(target);
    final edge = adjacent.edge(top: down, x: x + scope.config.lineAnchor * adjacent.painter.width);
    return TextPosition(offset: adjacent.start + edge.offset, affinity: edge.affinity);
  }
}
