part of 'select.dart';

/// 只处理虚拟列表中正在构建的纯文本候选。搜索、读屏和回填仍用完整的 SelectOption。
abstract final class _OptionCaption {
  static Widget _line(Object label) => Div(
    style: const Style(maxLines: 1, textOverflow: .ellipsis),
    child: label,
  );

  static Widget build(BuildContext context, List<SelectOption<Object>> options, int index, Style style, double width) {
    final option = options[index];
    final label = option.label ?? option.value;
    if (label is! String || label.length < 3 || options.length == 1) return _line(label);
    // 普通短标签直接交给原来的单行排版；有尾饰的剩余宽度到布局阶段才确定。
    final fontSize = style.fontSize ?? Div.of(context).textStyle.fontSize ?? 16;
    final em = MediaQuery.textScalerOf(context).scale(fontSize) + (style.letterSpacing ?? 0);
    final room = option.trailing == null ? (width - (style.padding?.horizontal ?? 0)) / em : 0.0;
    final common = _hiddenPrefix(options, index, label, room);
    if (common == 0) return _line(label);
    return LayoutBuilder(
      builder: (context, constraints) =>
          _line(_fit(context, label, common, style.direction ?? Directionality.of(context), constraints.maxWidth)),
    );
  }

  /// 只查有限邻域，不预遍历整表。相同前缀可以跨过中间的禁用项、其他标签或自定义行。
  static int _hiddenPrefix(List<SelectOption<Object>> options, int index, String label, double room) {
    if (label.length <= room) return 0;
    var common = 0;
    for (var i = math.max(0, index - 8); i <= math.min(options.length - 1, index + 8); i++) {
      if (i == index) continue;
      final other = options[i].label ?? options[i].value;
      if (other is! String || other == label) continue;
      final limit = math.min(label.length, other.length);
      var offset = 0;
      while (offset < limit && label.codeUnitAt(offset) == other.codeUnitAt(offset)) {
        offset++;
      }
      if (offset > common) common = offset;
    }
    // 足以放下前缀、差异字和省略号的行，无需额外的 LayoutBuilder 或文字测量。
    return common < 2 || common + 2 <= room ? 0 : common;
  }

  /// 实际排版溢出后才投影。多选预留余数，单项优先保留差异所在的词。
  static String _fit(
    BuildContext context,
    String label,
    int common,
    TextDirection direction,
    double width, {
    Style? field,
    ({String first, int total, String Function(double) crop})? group,
  }) {
    final style = Div.of(context).textStyle.merge(field == null ? null : Style.toTextStyle(field));
    final painter = flutter.TextPainter(
      textDirection: direction,
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
      ellipsis: '…',
    );
    bool fits(String text) {
      painter.text = TextSpan(text: text, style: style);
      painter.layout(maxWidth: width);
      return !painter.didExceedMaxLines;
    }

    try {
      if (fits(label)) return label;
      if (group != null) {
        // 余数保持独立的从左到右数字串。极窄时连首字与省略号都放不下，改为全部未展示项的数量。
        String count(int n) => '\u2066+$n\u2069';
        final (:first, :total, :crop) = group;
        final suffix = ' ${count(total - 1)}';
        String summary(String prefix) => '\u2068$prefix\u2069$suffix';
        final whole = summary(first);
        if (first.isNotEmpty && fits(whole)) return whole;
        // 连首项也溢出时才查同前缀邻项，复用单选的差异词投影，余量始终独立于正文。
        if (fits(suffix) && painter.width < width) {
          final distinct = crop(width - painter.width);
          if (distinct != first && fits('$distinct$suffix')) return '$distinct$suffix';
        }
        final parts = first.characters.toList(growable: false);
        return _longest(parts.length - 1, fits, (n) => summary('${parts.take(n).join().trimRight()}…'), count(total));
      }
      final clusters = label.characters.toList(growable: false);
      var offset = 0, pivot = 0;
      while (pivot < clusters.length - 1 && offset + clusters[pivot].length <= common) {
        offset += clusters[pivot++].length;
      }
      final range = TextSelection(baseOffset: offset, extentOffset: offset + clusters[pivot].length);
      if (pivot < 2 || painter.getBoxesForSelection(range).isNotEmpty) return label;
      final word = painter.getWordBoundary(TextPosition(offset: offset));
      var start = pivot;
      while (start > 2 && offset > word.start) {
        offset -= clusters[--start].length;
      }
      String preview(int count) {
        final body = count <= 2 ? count : count - 1;
        final from = math.max(start, math.min(pivot - body ~/ 2, clusters.length - body));
        final end = math.min(clusters.length, from + body);
        final head = math.min(from - 1, count - (end - from));
        final prefix = clusters.take(head).join().trimRight();
        final tail = clusters.getRange(from, end).join().trim();
        // FSI / PDI 让正文自己决定双向排版，避免 RTL 菜单把英语或中文的尾省略号挪到开头。
        return '\u2068$prefix…$tail${end < clusters.length ? '…' : ''}\u2069';
      }

      return _longest(clusters.length - 1, fits, preview, label);
    } finally {
      painter.dispose();
    }
  }

  /// 只查对数个候选长度，不在长标题上逐字截断、重新排版。
  static String _longest(int high, bool Function(String) fits, String Function(int) preview, String result) {
    var low = 1;
    while (low <= high) {
      final mid = (low + high) ~/ 2;
      final value = preview(mid);
      if (fits(value)) {
        result = value;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }
}
