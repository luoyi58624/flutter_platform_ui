part of 'engine.dart';

typedef _TextLine = ({ui.LineMetrics line, double top, double bottom});

/// 普通文本的选区适配：登记、内容查询、几何与选中绘制各自保留原有语义。
///
/// 只读取所属引擎的排版结果，选区与参与者的缓存由本对象管理；
/// 手势、自动滚动和附属控件继续交给公共选择会话。
final class _TextSelectionAdapter extends SelectionContent {
  _TextSelectionAdapter(this._engine);

  final TextEngine _engine;
  BoundSelectionParticipant? _participant;
  List<_TextLine>? _bands;
  ({TextRange range, Offset origin, Size size, bool trailingBreak, List<Rect> rects})? _rects;
  double? _breakWidth;

  BoundSelectionParticipant? get participant => _participant;

  BoundSelectionParticipant _ensureParticipant() {
    final host = _engine._host!;
    return _participant ??= BoundSelectionParticipant(
      box: host,
      contentOf: () => this,
      styleOf: () => host.style,
      nodeOf: () => host.ownerNode,
      participatesOf: () => _engine.rawChild != null && host.style?.userSelect != ElUserSelect.none,
      lastHitCursorOf: () => _showsSelectableTextCursor && _engine._lastHitIncludedTextContent,
      textDirectionOf: () => host.committedResolvedStyle.inheritedBox.direction ?? TextDirection.ltr,
      fallbackWidthOf: () => host.boxSize.width,
      selectionPaintOf: _resolveSelectionPaint,
    );
  }

  /// 挂载、卸载和 userSelect 变化时重新解析所属文档；不在任何文档根下的文字不创建参与者。
  void syncSelectionParticipation() {
    final host = _engine._host;
    if (host == null) return;
    final participant = _participant;
    if (!host.attached) {
      participant?.detachFromSelectionRoot();
    } else if (participant != null) {
      participant.reattachSelectionRoot();
    } else if (hasSelectionRegistrarAbove(host)) {
      _ensureParticipant().reattachSelectionRoot();
      // 从纯文字切换为可选内容后，选区背景与字形需要整体合成。
      if (host.committedResolvedStyle.box.opacity != null) host.markNeedsCompositingBitsUpdate();
    }
  }

  /// 原文、样式或排版变化时一起释放选区几何缓存；选中字色覆盖层由排版器自行作废。
  void clearPaintCache() {
    _bands = null;
    _rects = null;
    _breakWidth = null;
  }

  /// 在宿主的溢出裁剪内绘制文字，选中字形只绘制一次。
  void paintText(
    Canvas canvas,
    Offset offset,
    TextPaintInput input, {
    TextRange? selection,
    Color? selectionColor,
    Color? selectionTextColor,
  }) {
    final painter = _engine._painter;
    final origin = offset + _engine.textPaintOrigin;
    if (selection != null &&
        selectionColor != null &&
        selectionTextColor == null &&
        painter.text!.visitChildren((s) => s.style?.background == null && s.style?.backgroundColor == null)) {
      _paintBackground(canvas, offset, _paintRects(selection), selectionColor);
      selection = null;
    }
    final rects = selection == null ? const <Rect>[] : _paintRects(selection);
    final full = selection?.start == 0 && selection?.end == _engine._plain.length;
    final mirror =
        _engine._icon && (_engine.rawChild as IconData).matchTextDirection && input.textDirection == TextDirection.rtl;
    if (mirror) {
      canvas.save();
      canvas.translate(origin.dx * 2 + painter.width, 0);
      canvas.scale(-1, 1);
    }
    painter.paintWithSelection(
      canvas,
      origin,
      rects.isEmpty ? rects : [for (final rect in rects) rect.shift(offset)],
      selectionColor: selectionColor,
      selectedTextColor: selectionTextColor,
      full: full,
      // 覆盖层替换字色时不再叠加渐变；未替换字色的覆盖层保持正文渐变。
      paintLayer: (canvas, layer, origin) => _engine._paintText(
        canvas,
        origin,
        input,
        layer,
        selected: selectionTextColor != null && !identical(layer, painter),
      ),
    );
    if (rects.isNotEmpty) {
      full ? _engine.debugSelectionUnclippedOverlayCount++ : _engine.debugSelectionClipRectOverlayCount++;
    }
    if (mirror) canvas.restore();
  }

  @override
  Rect? get selectionHitTestBounds => _lineBands()
      .map((b) => Rect.fromLTRB(b.line.left, b.top, b.line.left + b.line.width, b.bottom))
      .fold<Rect?>(null, (a, b) => a?.expandToInclude(b) ?? b)
      ?.shift(_engine.textPaintOrigin);
  @override
  bool selectionContainsLocalPosition(Offset localPosition) =>
      _engine.hitTestContent(BoxHitTestResult(), localPosition);
  @override
  int get selectionTextLength => _engine._plain.length;

  @override
  bool get selectionAddsParagraphBreak {
    var parent = _engine._host?.parent;
    // Padding、约束等单子包装不创建段落，遇到 Column 等块布局则停止。
    while (parent is RenderProxyBox || parent is RenderShiftedBox) {
      parent = parent!.parent;
    }
    // WidgetSpan 的直属文字属于同一段落，段尾由父段落统一表达。
    return parent is! ElRenderView || parent.content is! TextEngine;
  }

  /// 保留内联占位符与零宽字符偏移的原文字素边界。
  @override
  CharacterBoundary get selectionCharacterBoundary => CharacterBoundary(_engine._plain);

  @override
  int selectionOffsetForLocalPosition(Offset position, {required double fallbackHalfWidth}) =>
      _engine._constraints == null
      ? (position.dx <= fallbackHalfWidth / 2 ? 0 : _engine._plain.length)
      : _engine._painter
            .getPositionForOffset(position - _engine.textPaintOrigin)
            .offset
            .clamp(0, _engine._plain.length);
  @override
  String selectionTextForRange(TextRange range) {
    return _selectionText(_engine._plain, _range(range));
  }

  @override
  SelectionTextSnapshot captureSelectionText() {
    // 内联占位符仍占逻辑偏移，切片后再过滤，离屏扩选才能沿用原范围。
    final plain = _engine._plain;
    return (length: plain.length, textForRange: (range) => _selectionText(plain, range));
  }

  @override
  SelectionTextSnapshot? captureSelectionSource() {
    final source = _TextResolution.sourceOf(_engine.rawChild);
    if (source == null || source == _engine._plain) return null;
    return (length: source.length, textForRange: (range) => _selectionText(source, range));
  }

  static String _selectionText(String plain, TextRange range) =>
      plain.substring(range.start, range.end).replaceAll(RegExp('[\u200b\u2060\ufffc]'), '');

  TextRange _range(TextRange range) =>
      TextRange(start: range.start.clamp(0, _engine._plain.length), end: range.end.clamp(0, _engine._plain.length));
  @override
  TextRange selectionWordBoundaryAt(int offset) {
    final probe = offset.clamp(0, math.max(0, _engine._plain.length - 1)).toInt();
    for (final match in CjkRun._pattern.allMatches(_engine._plain)) {
      if (match.start <= probe && probe < match.end) return TextRange(start: match.start, end: match.end);
    }
    return _engine._constraints == null
        ? TextRange.collapsed(probe)
        : _engine._painter.getWordBoundary(TextPosition(offset: offset.clamp(0, _engine._plain.length)));
  }

  @override
  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) {
    if (_engine._constraints == null || _engine._plain.isEmpty) return null;
    final position = TextPosition(offset: offset.clamp(0, _engine._plain.length));
    return SelectionCaretGeometry(
      position: _engine.textPaintOrigin + _engine._painter.getOffsetForCaret(position, Rect.zero),
      lineHeight: _engine._painter.getFullHeightForCaret(position, Rect.zero),
    );
  }

  @override
  SelectionLineGeometry? selectionLineGeometryAt(int offset, {required double fallbackWidth}) {
    final caret = selectionCaretGeometryAt(offset);
    if (caret == null) return null;
    final line = _nearestLine(caret.position.dy - _engine.textPaintOrigin.dy + caret.lineHeight / 2)?.line;
    if (line == null) return null;
    return SelectionLineGeometry(
      lineTop: _engine.textPaintOrigin.dy + line.baseline - line.ascent,
      lineHeight: line.height,
      lineLeft: _engine.textPaintOrigin.dx + line.left,
      lineRight: _engine.textPaintOrigin.dx + line.left + line.width,
    );
  }

  _TextLine? _nearestLine(double y) {
    final bands = _lineBands();
    if (bands.isEmpty) return null;
    double distance(_TextLine band) => (band.line.baseline - band.line.ascent + band.line.height / 2 - y).abs();
    return bands.reduce((a, b) => distance(a) <= distance(b) ? a : b);
  }

  List<_TextLine> _lineBands() {
    if (_engine._constraints == null) return const [];
    if (_bands != null) return _bands!;
    final metrics = _engine._painter.computeLineMetrics();
    final boxes = getBoxesForSelectionForTest(0, _engine._plain.length);
    final bands = <_TextLine>[];
    var boxIndex = 0;
    for (var i = 0; i < metrics.length; i++) {
      final line = metrics[i];
      final rawTop = line.baseline - line.ascent;
      final rawBottom = rawTop + line.height;
      var top = rawTop;
      var bottom = rawBottom;
      while (boxIndex < boxes.length && boxes[boxIndex].toRect().center.dy <= rawBottom + .5) {
        final box = boxes[boxIndex++];
        if (box.toRect().center.dy < rawTop - .5) continue;
        top = math.min(top, box.top);
        bottom = math.max(bottom, box.bottom);
      }
      top = top.floorToDouble();
      bottom = bottom.ceilToDouble();
      if (i == 0) top = math.max(top, math.min(0, boxes.isEmpty ? 0 : boxes.first.top.floorToDouble()));
      if (i == metrics.length - 1) {
        bottom = math.min(
          bottom,
          math.max(_engine._painter.height, boxes.isEmpty ? 0 : boxes.last.bottom.ceilToDouble()),
        );
      }
      if (bands.isNotEmpty && bottom == bands.last.bottom) {
        top = bands.last.top;
      } else if (bands.isNotEmpty && top > bands.last.top + .5 && top < bands.last.bottom) {
        top = bands.last.bottom;
      }
      bands.add((line: line, top: top, bottom: bottom));
    }
    return _bands = bands;
  }

  List<TextBox> getBoxesForSelectionForTest(int start, int end) => _engine._constraints == null
      ? const []
      : _engine._painter.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end));
  @override
  List<Rect> selectionPaintRectsForRange(TextRange range) => [
    ..._textSelectionRects(range),
    ..._selectionBreakRects(range),
  ];

  List<Rect> _textSelectionRects(TextRange range) {
    final safe = _range(range);
    final result = <Rect>[];
    final bands = _lineBands();
    var index = 0;
    for (final box in getBoxesForSelectionForTest(safe.start, safe.end)) {
      if (box.toRect().isEmpty) continue;
      // 子参与者已有实际选区时由它绘制；独立几何查询仍返回完整占位盒。
      final placeholderIndex = (_engine._painter.inlinePlaceholderBoxes ?? const <TextBox>[]).indexWhere(
        (placeholder) => placeholder.toRect() == box.toRect(),
      );
      if (placeholderIndex >= 0 &&
          selectionParticipantsOf([_engine._children()[placeholderIndex]])
              .any((participant) => participant.currentSelectionRange?.isCollapsed == false)) {
        continue;
      }
      while (index < bands.length - 1 &&
          box.toRect().center.dy > bands[index].line.baseline + bands[index].line.descent + .5) {
        index++;
      }
      final line = bands.isEmpty ? null : bands[index];
      result.add(
        Rect.fromLTRB(
          box.left,
          line?.top ?? box.top,
          box.right,
          line?.bottom ?? box.bottom,
        ).shift(_engine.textPaintOrigin),
      );
    }
    return result;
  }

  static final _hardBreak = RegExp(r'\r\n|[\r\n\u2028\u2029]');

  /// 换行标记与编辑器一样取正文空格宽度，缓存随字体、缩放与排版一起失效。
  double get _selectionBreakWidth {
    if (_breakWidth case final width?) return width;
    if (_engine._input == null) return 1;
    final painter = _engine._painter;
    // 测量副本沿用正文的段落参数，只把文本换成根样式下的一个空格。
    final probe = painter.syncMeasurer()
      ..text = TextSpan(text: ' ', style: painter.text!.style)
      ..layout();
    return _breakWidth = math.max(1, probe.width);
  }

  List<Rect> _selectionBreakRects(TextRange range) {
    if (_engine._constraints == null) return const [];
    final safe = _range(range);
    if (safe.isCollapsed) return const [];
    final plain = _engine._plain;
    final offsets = <int>{};
    for (final match in _hardBreak.allMatches(plain)) {
      if (match.start >= safe.end) break;
      if (match.end > safe.start) offsets.add(match.start);
      // 范围到达末尾空行时也留下窄色块，与编辑器的空行反馈一致。
      if (match.end == plain.length && safe.end == plain.length) offsets.add(plain.length);
    }
    if (safe.end == plain.length && (_participant?.selectionIncludesTrailingBreak ?? false)) offsets.add(plain.length);
    if (offsets.isEmpty) return const [];
    final width = _selectionBreakWidth;
    final painter = _engine._painter;
    return [for (final offset in offsets) ?_breakRect(offset, width, painter)];
  }

  Rect? _breakRect(int offset, double width, TextPainter painter) {
    final position = TextPosition(offset: offset);
    final caret = painter.getOffsetForCaret(position, Rect.zero);
    final height = painter.getFullHeightForCaret(position, Rect.zero);
    final band = _nearestLine(caret.dy + height / 2);
    if (band == null) return null;
    // RTL 的段尾位于左侧，标记向左延伸，不能压到已有文字字框上。
    final left = caret.dx - (painter.textDirection == TextDirection.rtl ? width : 0);
    return Rect.fromLTRB(left, band.top, left + width, band.bottom).shift(_engine.textPaintOrigin);
  }

  @override
  List<Rect> adjustedSelectionPaintRectsForRange(TextRange range, {required Size nodeSize}) {
    final bands = _lineBands();
    final bounds = Rect.fromLTRB(
      0,
      math.min(0, bands.isEmpty ? 0 : bands.first.top + _engine.textPaintOrigin.dy),
      nodeSize.width,
      math.max(nodeSize.height, bands.isEmpty ? nodeSize.height : bands.last.bottom + _engine.textPaintOrigin.dy),
    );
    return [
      for (final rect in _textSelectionRects(range))
        if (!rect.intersect(bounds).isEmpty) rect.intersect(bounds),
      // 自然宽度文本的行尾标记允许超出字框，纵向仍严格限于本节点行带。
      for (final rect in _selectionBreakRects(range))
        if (rect.bottom > bounds.top && rect.top < bounds.bottom)
          Rect.fromLTRB(rect.left, math.max(rect.top, bounds.top), rect.right, math.min(rect.bottom, bounds.bottom)),
    ];
  }

  List<Rect> _paintRects(TextRange range) {
    final origin = _engine.textPaintOrigin;
    final size = _engine._host!.size;
    final trailingBreak = _participant!.selectionIncludesTrailingBreak;
    final cache = _rects;
    if (cache != null &&
        cache.range == range &&
        cache.origin == origin &&
        cache.size == size &&
        cache.trailingBreak == trailingBreak) {
      return cache.rects;
    }
    final rects = _participant!.adjustedSelectionPaintRectsForRange(range);
    _rects = (range: range, origin: origin, size: size, trailingBreak: trailingBreak, rects: rects);
    return rects;
  }

  void _paintBackground(Canvas canvas, Offset offset, List<Rect> rects, Color color) {
    final paint = Paint()..color = color;
    paint.isAntiAlias = false;
    for (final rect in rects) {
      canvas.drawRect(rect.shift(offset), paint);
    }
  }

  @override
  void paintSelectionRange(Canvas canvas, Offset offset, TextRange range, Color color, {required Size nodeSize}) =>
      _paintBackground(canvas, offset, adjustedSelectionPaintRectsForRange(range, nodeSize: nodeSize), color);

  bool get _showsSelectableTextCursor =>
      (_participant?.hasEnabledSelectionRoot ?? false) &&
      _engine._host!.style?.userSelect != ElUserSelect.none &&
      selectionTextLength > 0;

  OnSelectionPaint _resolveSelectionPaint() => _engine._host?.resolveSelectionPaint() ?? OnSelectionPaint.empty;

  /// 测试读取选中文字前景色覆盖后的文本树。
  InlineSpan? selectedTextOverlaySpanForTest() {
    final span = _engine._painter.text;
    return span == null
        ? null
        : TextStyleAdapter.selectionOverlaySpan(span, textColor: _participant?.effectiveSelectionTextColor);
  }

  /// 随所属文本引擎释放参与者和选中覆盖层。
  void dispose() {
    _participant?.dispose();
    _participant = null;
    clearPaintCache();
  }
}

/// CJK 连跑判定，供双击选词使用。
abstract final class CjkRun {
  static final _pattern = RegExp(
    r'[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\u3040-\u30ff\u31f0-\u31ff\uac00-\ud7af\u{20000}-\u{2fa1f}]+',
    unicode: true,
  );

  /// 供选区根判断双击范围是否为完整 CJK 连跑。
  static bool matches(String text, TextRange range) =>
      range.isValid &&
      !range.isCollapsed &&
      range.end <= text.length &&
      _pattern.matchAsPrefix(text, range.start)?.end == range.end;
}
