part of 'engine.dart';

typedef _TextLine = ({ui.LineMetrics line, double top, double bottom});

/// 普通文本的选区适配：登记、内容查询、几何与选中绘制各自保留原有语义。
///
/// 只读取所属引擎的排版结果，选区与参与者的缓存由本对象管理；
/// 手势、自动滚动和附属控件继续交给公共选择会话。
final class _TextSelectionAdapter extends SelectionContent {
  _TextSelectionAdapter(this._engine) {
    assert(++BenchmarkProbe.textSelectionAdapterCount > 0);
  }

  final TextEngine _engine;
  BoundSelectionParticipant? _participant;
  List<_TextLine>? _bands;
  ({TextRange range, Offset origin, Size size, Rect? inline, bool trailingBreak, List<Rect> rects})? _rects;
  double? _breakWidth;
  // 仅在断言中计数；不让所有普通文字节点常驻两份测试状态。
  int fullPaintCount = 0;
  int partialPaintCount = 0;

  BoundSelectionParticipant _ensureParticipant() {
    final host = _engine._host!;
    return _participant ??= .new(
      box: host,
      contentOf: () => this,
      userSelectOf: () => host.committedResolvedStyle.userSelect,
      participatesOf: () => _engine._source != null && host.committedResolvedStyle.userSelect != .none,
      lastHitCursorOf: () => _showsSelectableTextCursor && _engine._lastHitIncludedTextContent,
      textDirectionOf: () => _engine._direction(host.committedResolvedStyle),
      fallbackWidthOf: () => host.boxSize.width,
      selectionPaintOf: () => host.selectionPaint,
    );
  }

  /// 原文、样式或排版变化时一起释放选区几何缓存；选中字色覆盖层由排版器自行作废。
  void clearPaintCache() {
    _bands = null;
    _rects = null;
    _breakWidth = null;
  }

  /// 在宿主的溢出裁剪内绘制文字，选中字形只绘制一次。
  void paintText(Canvas canvas, Offset offset, TextRange range) {
    final participant = _participant!;
    final selectionColor = participant.effectiveSelectionBgColor;
    final selectionTextColor = participant.effectiveSelectionTextColor;
    final rects = _paintRects(range);
    final painter = _engine._painter;
    final origin = offset + _engine.textPaintOrigin;
    if (selectionTextColor == null &&
        painter.text!.visitChildren((s) => s.style?.background == null && s.style?.backgroundColor == null)) {
      _paintBackground(canvas, offset, rects, selectionColor);
      painter.paint(canvas, origin);
      return;
    }
    final full = range.start == 0 && range.end == _engine._plain.length;
    painter.paintWithSelection(
      canvas,
      origin,
      rects.isEmpty ? rects : [for (final rect in rects) rect.shift(offset)],
      selectionColor: selectionColor,
      selectedTextColor: selectionTextColor,
      full: full,
    );
    if (rects.isNotEmpty) {
      assert((full ? ++fullPaintCount : ++partialPaintCount) > 0);
    }
  }

  @override
  Rect? get selectionHitTestBounds => _lineBands()
      .map((b) => Rect.fromLTRB(b.line.left, b.top, b.line.left + b.line.width, b.bottom))
      .fold<Rect?>(null, (a, b) => a?.expandToInclude(b) ?? b)
      ?.shift(_engine.textPaintOrigin);
  @override
  bool selectionContainsLocalPosition(Offset localPosition) => _engine.hitTestContent(.new(), localPosition);
  @override
  int get selectionTextLength => _engine._plain.length;

  @override
  List<int>? get selectionPlaceholderOffsets => _engine._hasInline ? _engine.structure._placeholderOffsets : null;

  @override
  String get selectionLayoutText => _engine._plain;

  @override
  int selectionOffsetForLocalPosition(Offset position, {required double fallbackHalfWidth}) {
    if (!_engine._hasLayout) return position.dx <= fallbackHalfWidth / 2 ? 0 : _engine._plain.length;
    final painter = _engine._painter;
    var local = position - _engine.textPaintOrigin;
    final glyph = painter.getClosestGlyphForOffset(local);
    // 双向文字交界处有两个逻辑插入点。视觉边缘与相邻正文一致，反向片段内部仍按字形取点。
    if (glyph != null && glyph.writingDirection != painter.textDirection) {
      final box = glyph.graphemeClusterLayoutBounds;
      // 字形边缘可能落在亚像素上，向外探半个逻辑像素，避免取整后仍命中原字形。
      final adjacent = Offset(local.dx < box.center.dx ? box.left - .5 : box.right + .5, local.dy);
      if (painter.getClosestGlyphForOffset(adjacent)?.writingDirection == painter.textDirection) local = adjacent;
    }
    return painter.getPositionForOffset(local).offset.clamp(0, _engine._plain.length);
  }

  @override
  String selectionTextForRange(TextRange range) => _selectionText(_engine._plain, _range(range));

  // 只过滤字体图标和组件占位，不删除正文中的零宽空格与连接符。
  static String _selectionText(String plain, TextRange range) => range.textInside(plain).replaceAll('\ufffc', '');

  @override
  SelectionTextSnapshot captureSelectionText() {
    // 保留原始 UTF-16 偏移，行内占位在文档导出时才移除。
    final plain = _engine._plain;
    return (length: plain.length, textForRange: (range) => _selectionText(plain, range));
  }

  @override
  SelectionTextSnapshot? captureSelectionSource() {
    final source = _TextResolution.sourceOf(_engine._source);
    if (source == null || source == _engine._plain) return null;
    return (length: source.length, textForRange: (range) => _selectionText(source, range));
  }

  TextRange _range(TextRange range) =>
      .new(start: range.start.clamp(0, _engine._plain.length), end: range.end.clamp(0, _engine._plain.length));

  @override
  TextRange selectionWordBoundaryAt(int offset) => !_engine._hasLayout
      ? .collapsed(offset)
      : _engine._painter.getWordBoundary(.new(offset: offset.clamp(0, _engine._plain.length)));

  @override
  TextRange selectionParagraphBoundaryAt(int offset) => ParagraphBoundary(_engine._plain).getTextBoundaryAt(offset);

  @override
  SelectionCaretGeometry? selectionCaretGeometryAt(int offset) {
    if (!_engine._hasLayout || _engine._plain.isEmpty) return null;
    final position = TextPosition(offset: offset.clamp(0, _engine._plain.length));
    return .new(
      position: _engine.textPaintOrigin + _engine._painter.getOffsetForCaret(position, .zero),
      lineHeight: _engine._painter.getFullHeightForCaret(position, .zero),
    );
  }

  @override
  SelectionLineGeometry? selectionLineGeometryAt(int offset, {required double fallbackWidth}) {
    final caret = selectionCaretGeometryAt(offset);
    if (caret == null) return null;
    final line = _nearestLine(caret.position.dy - _engine.textPaintOrigin.dy + caret.lineHeight / 2)?.line;
    if (line == null) return null;
    return .new(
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
    if (!_engine._hasLayout) return const [];
    if (_bands != null) return _bands!;
    final metrics = _engine._painter.computeLineMetrics();
    final boxes = _engine.boxesForRange(0, _engine._plain.length);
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

  /// 占位与普通字框必须按同一条分界线归行，不能按离哪个行中心更近来猜。
  static int _lineIndex(List<_TextLine> bands, double y, [int index = 0]) {
    while (index < bands.length - 1 && y > bands[index].line.baseline + bands[index].line.descent + .5) {
      index++;
    }
    return index;
  }

  /// 单行子文字自行着色，但底色属于父段落的行。把整行上下沿反算到子盒内，
  /// 抵消占位缩放和上下标位移；多行组件和非平移变换仍按各自的排版绘制。
  Rect? _inlineBounds() {
    final host = _engine._host;
    final data = host?.parentData;
    if (host == null || data is! DivTextParentData || !data.paintable) return null;
    final parent = host.parent;
    if (parent is! RenderDiv) return null;
    final outer = parent.content;
    final document = _participant?.registrar;
    if (outer is! TextEngine || document == null || outer.selectionParticipant?.registrar != document) return null;
    if (_lineBands().length != 1) return null;
    final transform = host.committedResolvedStyle.box.transform;
    final shift = transform == null ? Offset.zero : MatrixUtils.getAsTranslation(transform.toMatrix4());
    if (shift == null || shift.dx != 0) return null;
    final bands = outer._selection._lineBands();
    if (bands.isEmpty) return null;
    final band = bands[_lineIndex(bands, data.offset.dy + host.size.height * data.scale / 2)];
    final inherited = outer._selection._inlineBounds();
    final top = inherited == null ? band.top : inherited.top - outer.textPaintOrigin.dy;
    final bottom = inherited == null ? band.bottom : inherited.bottom - outer.textPaintOrigin.dy;
    double local(double y) => (y - data.offset.dy) / data.scale - shift.dy;
    return .fromLTRB(0, local(top), host.size.width, local(bottom));
  }

  @override
  List<Rect> selectionPaintRectsForRange(TextRange range) => [
    ..._textSelectionRects(range, _inlineBounds()),
    ..._selectionBreakRects(range),
  ];

  List<Rect> _textSelectionRects(TextRange range, Rect? inlineBounds) {
    final safe = _range(range);
    final boxes = _engine.boxesForRange(safe.start, safe.end);
    if (boxes.isEmpty) return const [];
    final result = <Rect>[];
    final bands = _lineBands();
    // 文档只给实际文字着色。可选子项自行绘制，禁选或未登记的占位也不能由父段补色。
    final inline = _engine._hasInline && _participant?.currentSelectionRange != null
        ? _engine._painter.inlinePlaceholderBoxes?.map((box) => box.toRect()).toSet()
        : null;
    final origin = _engine.textPaintOrigin;
    var index = 0;
    for (final box in boxes) {
      final rect = box.toRect();
      if (rect.isEmpty || (inline?.contains(rect) ?? false)) continue;
      if (inlineBounds != null) {
        // HTML 行内文字按字符宽度着色，按键的边框和水平内边距不属于文字。
        result.add(Rect.fromLTRB(box.left + origin.dx, inlineBounds.top, box.right + origin.dx, inlineBounds.bottom));
        continue;
      }
      index = _lineIndex(bands, rect.center.dy, index);
      final line = bands.isEmpty ? null : bands[index];
      result.add(Rect.fromLTRB(box.left, line?.top ?? box.top, box.right, line?.bottom ?? box.bottom).shift(origin));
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
    if (!_engine._hasLayout) return const [];
    final safe = _range(range);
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

  Rect? _breakRect(int offset, double width, flutter.TextPainter painter) {
    final position = TextPosition(offset: offset);
    final caret = painter.getOffsetForCaret(position, .zero);
    final height = painter.getFullHeightForCaret(position, .zero);
    final band = _nearestLine(caret.dy + height / 2);
    if (band == null) return null;
    // RTL 的段尾位于左侧，标记向左延伸，不能压到已有文字字框上。
    final left = caret.dx - (painter.textDirection == .rtl ? width : 0);
    return Rect.fromLTRB(left, band.top, left + width, band.bottom).shift(_engine.textPaintOrigin);
  }

  @override
  List<Rect> adjustedSelectionPaintRectsForRange(TextRange range, {required Size nodeSize}) =>
      _adjustedRects(range, nodeSize, _inlineBounds());

  List<Rect> _adjustedRects(TextRange range, Size nodeSize, Rect? inline) {
    final bands = _lineBands();
    final bounds =
        inline ??
        Rect.fromLTRB(
          0,
          math.min(0, bands.isEmpty ? 0 : bands.first.top + _engine.textPaintOrigin.dy),
          nodeSize.width,
          math.max(nodeSize.height, bands.isEmpty ? nodeSize.height : bands.last.bottom + _engine.textPaintOrigin.dy),
        );
    return [
      for (final rect in _textSelectionRects(range, inline))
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
    final inline = _inlineBounds();
    final trailingBreak = _participant!.selectionIncludesTrailingBreak;
    final cache = _rects;
    if (cache != null &&
        cache.range == range &&
        cache.origin == origin &&
        cache.size == size &&
        cache.inline == inline &&
        cache.trailingBreak == trailingBreak) {
      return cache.rects;
    }
    final rects = _adjustedRects(range, size, inline);
    _rects = (range: range, origin: origin, size: size, inline: inline, trailingBreak: trailingBreak, rects: rects);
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
      _engine._host!.committedResolvedStyle.userSelect != .none &&
      selectionTextLength > 0;

  /// 随所属文本引擎释放参与者和选中覆盖层。
  void dispose() {
    _participant?.dispose();
    _participant = null;
    clearPaintCache();
  }
}

/// 触摸在中日韩文字上按字素推进，不改变鼠标使用的词边界。
abstract final class CjkRun {
  static final _pattern = RegExp(
    r'[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\u3040-\u30ff\u31f0-\u31ff\uac00-\ud7af\u{20000}-\u{2fa1f}]+',
    unicode: true,
  );

  /// 判断整个范围是否只含中日韩文字。
  static bool matches(String text, TextRange range) =>
      range.isValid &&
      !range.isCollapsed &&
      range.end <= text.length &&
      _pattern.matchAsPrefix(text, range.start)?.end == range.end;
}
