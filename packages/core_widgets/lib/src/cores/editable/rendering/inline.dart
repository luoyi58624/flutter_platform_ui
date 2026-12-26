import '../../../../flutter_widgets.dart' show BuildContext, StringCharacters, TextAffinity, TextRange, Widget;
import '../document/document.dart' show editableLowerBound;

/// 将正则匹配交给上层构建行内组件。构建器返回 null 时保留原文。
typedef EditableInlineRules = Map<RegExp, Widget? Function(BuildContext, RegExpMatch)>;

/// 一处逻辑行内原文匹配及其构建器。匹配阶段不构建组件。
typedef EditableInlineMatch = ({RegExpMatch match, Widget? Function(BuildContext, RegExpMatch) builder});

/// 取一行中可用于替换的非重叠匹配，[composing] 使用行内偏移。
///
/// 越早出现的匹配优先。同一起点优先取较长片段，等长时按规则的迭代顺序。
List<EditableInlineMatch> editableInlineMatches(String text, TextRange composing, EditableInlineRules rules) {
  if (text.isEmpty || rules.isEmpty) return const [];
  final hasComposing = composing.isValid && composing.start < composing.end;
  Set<int>? graphemeBoundaries;

  RegExpMatch? seek(RegExp pattern, int offset) {
    while (offset < text.length) {
      final match = pattern.allMatches(text, offset).firstOrNull;
      if (match == null) return null;
      // 一些引擎会把位于代理对中的搜索起点移回字素开头。
      if (match.start < offset) {
        offset++;
        continue;
      }
      offset = match.start + 1;
      if (match.start == match.end) continue;
      if (hasComposing && match.start < composing.end && composing.start < match.end) {
        if (match.start >= composing.start) offset = composing.end;
        continue;
      }
      final boundaries = graphemeBoundaries ??= _graphemeBoundaries(text);
      if (boundaries.contains(match.start) && boundaries.contains(match.end)) return match;
    }
    return null;
  }

  final pending = {for (final pattern in rules.keys) pattern: seek(pattern, 0)};
  final matches = <EditableInlineMatch>[];
  var offset = 0;
  while (offset < text.length) {
    EditableInlineMatch? next;
    for (final rule in rules.entries) {
      var match = pending[rule.key];
      if (match == null) continue;
      if (match.start < offset) {
        // 以胜出的范围结尾重新搜索，保留原候选重叠部分之后的匹配。
        match = pending[rule.key] = seek(rule.key, offset);
        if (match == null) continue;
      }
      final previous = next?.match;
      if (previous == null ||
          match.start < previous.start ||
          (match.start == previous.start && match.end > previous.end)) {
        next = (match: match, builder: rule.value);
      }
    }
    if (next == null) break;
    matches.add(next);
    offset = next.match.end;
  }
  return matches;
}

Set<int> _graphemeBoundaries(String text) {
  final offsets = <int>{0};
  var offset = 0;
  for (final grapheme in text.characters) {
    offset += grapheme.length;
    offsets.add(offset);
  }
  return offsets;
}

/// 将已渲染的行内原文区间压成各占一个 UTF-16 单元的布局区间。
final class EditableInlineProjection {
  /// [ranges] 按原文顺序排列，各区间非空、互不重叠。
  EditableInlineProjection(Iterable<TextRange> ranges) : ranges = List.unmodifiable(ranges) {
    var removed = 0;
    for (final range in this.ranges) {
      assert(range.start >= (_sourceEnds.lastOrNull ?? 0) && range.end > range.start);
      removed += range.end - range.start - 1;
      _sourceEnds.add(range.end);
      _layoutEnds.add(range.end - removed);
    }
  }

  /// 已渲染组件覆盖的原文区间。
  final List<TextRange> ranges;

  final _sourceEnds = <int>[];
  final _layoutEnds = <int>[];

  /// 原文边缘可往返。原文区间内部依 [affinity] 落到组件前缘或后缘。
  int toLayout(int offset, {TextAffinity affinity = TextAffinity.downstream}) {
    final index = editableLowerBound(_sourceEnds, offset + 1);
    final removed = index == 0 ? 0 : _sourceEnds[index - 1] - _layoutEnds[index - 1];
    if (index == ranges.length || offset <= ranges[index].start) return offset - removed;
    return ranges[index].start - removed + (affinity == TextAffinity.upstream ? 0 : 1);
  }

  /// 将布局位置映回原文位置。
  int toSource(int offset) {
    final index = editableLowerBound(_layoutEnds, offset + 1) - 1;
    return index < 0 ? offset : offset + _sourceEnds[index] - _layoutEnds[index];
  }
}
