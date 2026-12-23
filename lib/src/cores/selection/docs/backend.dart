part of 'index.dart';

class const _DocumentHit(final Offset global, final List<ScrollViewport> viewports);

/// 手势锚点里保存的文档位置：成员身份、偏移与正文修订；正文替换后不能再沿用。
class const _DocumentPosition(final SelectionDocument document, final SelectionEndpoint edge, final int revision) {
  SelectionMember get member => edge.member;
  int get offset => edge.offset;

  @override
  bool operator ==(Object other) =>
      other is _DocumentPosition &&
      identical(document, other.document) &&
      edge == other.edge &&
      revision == other.revision;
  @override
  int get hashCode => Object.hash(identityHashCode(document), edge, revision);
}

class _DocumentSelectionAnchor(
  final SelectionDocument document,
  final Offset global,
  final SelectionUnit unit,
  final _DocumentPosition? fixed, {
  required final bool touch,
}) {
  _DocumentPosition? pressedCaret;
  bool followsCaret = false;
  _DocumentPosition? unitStart;
  _DocumentPosition? unitEnd;

  /// 长按拖动上一次落点所在的行带（成员本地坐标），换行判定的缓冲基准。
  ({SelectionParticipant participant, double top, double bottom})? line;
}

class _DocumentHandleAnchor(var _DocumentPosition fixed) {
  SelectionEndpoint? lastRaw;
}

/// 文档端点模型接入公共会话：字符 / 词 / 段、长按、句柄、快照与滚动目标。
class _DocumentSelectionBackend(final RenderSelectionView root) implements SelectionBackend {
  SelectionDocument get document => root.document;
  SelectionRegistry get _registry => root.registry;
  SelectionResolver get _resolver => root.resolver;

  @override
  bool get attached => root.attached && !root._disposed;
  @override
  bool get enabled => root.selectionEnabled && !root.isNested;
  @override
  Object get bindingIdentity => document;
  @override
  bool get supportsCaret => false;
  @override
  bool get isCollapsed => !document.hasSelection;
  @override
  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => root._endpoints;

  @override
  Iterable<Listenable> get geometryDependencies {
    final result = Set<Listenable>.identity();
    final edges = document.orderedEdges();
    if (edges != null) {
      final first = edges.$1.member.scrollSource, last = edges.$2.member.scrollSource;
      if (first != null) result.addAll(selectionScrollDependencies(first));
      if (last != null && last != first) result.addAll(selectionScrollDependencies(last));
    }
    return result;
  }

  _DocumentPosition? _capture(SelectionEndpoint? edge) =>
      edge == null ? null : _DocumentPosition(document, edge, edge.member.contentRevision);

  bool _valid(_DocumentPosition position) =>
      identical(position.document, document) &&
      _registry.orderOf(position.member) >= 0 &&
      position.revision == position.member.contentRevision;

  @override
  SelectionHit? hitTest(Offset global, {bool secondary = false}) {
    if (!attached || !enabled) return null;
    final source = root._hitSource(global);
    // 滑块和轨道命中前景画布时，不能把这次按下当作正文空白点击。正文命中的是画布的后代。
    if (source is RenderCustomPaint && source.foregroundPainter is ScrollbarPainter) return null;
    final hit = _DocumentHit(global, SelectionAutoScrollController.scrollAncestorsOf(source ?? root));
    if (secondary) {
      // 输入框只在真实文档高亮上让出右键，不能把其余区域投影到附近正文。
      final island = root._isInSelectionIsland(source);
      final selected = island ? isPositionSelected(global) : _menuOnSelection(global);
      if (island && !selected) return null;
      final scope = root._nestedRootAt(source) ?? root;
      return SelectionHit(
        value: hit,
        source: source,
        menuAllowed: scope.session.policy.enableContextMenu,
        menuSource: scope._sourceId,
        menuOnSelection: selected,
      );
    } else if (!root._canStart(source)) {
      return root._isInSelectionIsland(source)
          ? SelectionHit(value: hit, source: source, selectable: false, clearOnConfirmedTap: true)
          : null;
    }
    return SelectionHit(value: hit, source: source);
  }

  /// 右键按文本插入位置判断，首尾端点都属于选区；左键仍按实际绘制区域判断。
  bool _menuOnSelection(Offset global) {
    if (!document.hasSelection) return false;
    final point = _resolver.resolveForContextMenu(global);
    if (point == null) return false;
    final range = document.rangeOf(point.participant);
    return range != null && point.offset >= range.start && point.offset <= range.end;
  }

  @override
  bool isPositionSelected(Offset global) {
    final point = _resolver.resolve(global);
    if (point == null || !point.inside) return false;
    final range = document.rangeOf(point.participant);
    if (range == null) return false;
    return point.participant
        .selectionPaintRectsForRange(range)
        .any((rect) => rect.inflate(SelectionResolver._edgeTolerance).contains(point.local));
  }

  @override
  Object? prepareSelection(SelectionHit hit, SelectionUnit unit, {required bool extendFromAnchor}) {
    final target = hit.value;
    if (target is! _DocumentHit || !hit.selectable) return null;
    // 按下时重新确认文档序，捕获没有重新挂载的结构调整。
    document.invalidateOrder();
    if (unit != SelectionUnit.character && !(_resolver.resolve(target.global)?.inside ?? false)) return null;
    _DocumentPosition? fixed;
    if (extendFromAnchor) fixed = _capture(document.anchor);
    return _DocumentSelectionAnchor(
      document,
      target.global,
      unit,
      fixed,
      touch: root.session.activePointerKind == PointerDeviceKind.touch,
    );
  }

  @override
  bool isAnchorValid(Object anchor) {
    if (anchor is _DocumentSelectionAnchor) {
      if (!identical(anchor.document, document)) return false;
      final start = anchor.fixed ?? anchor.pressedCaret ?? anchor.unitStart;
      return start == null || _registry.orderOf(start.member) < 0 || start.revision == start.member.contentRevision;
    }
    if (anchor is! _DocumentHandleAnchor || !identical(anchor.fixed.document, document)) return false;
    if (_registry.orderOf(anchor.fixed.member) >= 0) return _valid(anchor.fixed);
    // 固定端成员被撤下时文档已把端点移到相邻成员，沿该范围继续本次手势。
    final replacement = _capture(document.anchor);
    if (replacement == null) return false;
    anchor.fixed = replacement;
    return true;
  }

  @override
  bool applySelection(Object anchor, Offset global, {required bool initial, required bool tap}) {
    if (!attached || anchor is! _DocumentSelectionAnchor || !identical(anchor.document, document)) return false;
    if (tap && anchor.fixed == null && anchor.touch) {
      clearSelection();
      return true;
    }
    final point = initial || tap ? _resolver.resolve(global) : _resolveDragPoint(global);
    root._dispatchWith(() {
      if (anchor.unit == SelectionUnit.character) {
        _selectCharacters(anchor, point, initial: initial, tap: tap);
      } else {
        _selectUnits(anchor, global, point, initial: initial);
      }
    });
    return true;
  }

  /// 鼠标、长按和句柄共用拖选取点：留白只沿用活动行，横向仍随指针更新。
  SelectionPointHit? _resolveDragPoint(Offset global) {
    final point = _resolver.resolve(global);
    if (root.session.shouldProjectSelectionOutsideLine(global)) return point;
    // 原子输入框按整个控件边界进出，不套用文字行带滞留。
    if (point != null && (point.participant.selectionIsAtomic || _lineBand(point) != null)) return point;
    final focus = document.focus;
    final participant = focus?.member.participant;
    final line = participant?.selectionLineGeometryAt(focus!.offset);
    if (participant == null || !participant.attached || line == null || line.lineHeight <= 0) return null;
    final local = participant.box.globalToLocal(global);
    return _resolver._leaf(participant, Offset(local.dx, line.lineTop + line.lineHeight / 2));
  }

  void _selectCharacters(
    _DocumentSelectionAnchor anchor,
    SelectionPointHit? point, {
    required bool initial,
    required bool tap,
  }) {
    if (tap && anchor.pressedCaret != null) return;
    if (initial) {
      final fixed = anchor.fixed;
      // Shift 沿用原固定端，包括已经滚出视口的行。
      if (fixed == null || fixed != _capture(document.anchor)) {
        final SelectionEndpoint? start;
        if (fixed != null) {
          start = _valid(fixed) ? fixed.edge : null;
        } else {
          final press = _resolver.resolve(anchor.global);
          start = press == null ? null : _focusEdge(press);
        }
        if (start == null) return;
        document.setEdges(start, start);
      }
      final start = _capture(document.anchor);
      if (tap && fixed == null) {
        anchor.pressedCaret = start;
      } else if (!tap) {
        anchor.unitStart = start;
        // 拖选成立前若原坐标已滚到另一字符，后续移动只落光标，直到抬起。
        anchor.followsCaret = anchor.pressedCaret != null && start != anchor.pressedCaret;
      }
    }
    if (point == null) return;
    final target = _focusEdge(point);
    if (anchor.followsCaret) {
      document.setEdges(target, target);
    } else {
      document.setFocus(target);
    }
  }

  void _selectUnits(_DocumentSelectionAnchor anchor, Offset global, SelectionPointHit? point, {required bool initial}) {
    if (initial) {
      final press = global == anchor.global ? point : _resolver.resolve(anchor.global);
      if (press == null || !press.inside) return;
      final range = _unitRange(press, anchor.unit, touch: anchor.touch);
      // `userSelect: all` 作用域内的第三击不改变已有的整体选区。
      if (range == null) return;
      document.setEdges(range.$1, range.$2, atomicScopes: true);
      anchor.unitStart = _capture(range.$1);
      anchor.unitEnd = _capture(range.$2);
      if (anchor.touch) anchor.line = _lineBand(press);
      if (global == anchor.global && anchor.fixed == null) return;
    }
    if (point == null) return;
    if (anchor.touch) {
      _extendTouch(anchor, point, global);
    } else {
      _extendMouse(anchor, point);
    }
  }

  /// 鼠标按词 / 段拖选：目标单位与固定单位在文档序上比较，向前取目标末端、向后取目标首端。
  void _extendMouse(_DocumentSelectionAnchor anchor, SelectionPointHit point) {
    final reference = anchor.fixed ?? anchor.unitStart;
    if (reference == null) return;
    var targetStart = _focusEdge(point);
    var targetEnd = targetStart;
    if (point.inside && !point.participant.selectionIsAtomic) {
      final range = _unitRange(point, anchor.unit, touch: false);
      if (range != null) (targetStart, targetEnd) = range;
    }
    final backwards = (document.compare(targetStart, reference.edge) ?? 0) < 0;
    final fixed = anchor.fixed ?? (backwards ? anchor.unitEnd : anchor.unitStart);
    if (fixed == null) return;
    document.setEdges(fixed.edge, backwards ? targetStart : targetEnd, atomicScopes: true);
  }

  /// 长按拖动按词扩展（AOSP `updateWordBasedSelection`）：起点单位整体保留，
  /// 活动端吸到命中词的远端，最少保留一个完整字素。连续 CJK 按字推进，向上越过块间空白不回吸上一段。
  /// 手指越过行界不足缓冲距离时仍按原行取点。
  void _extendTouch(_DocumentSelectionAnchor anchor, SelectionPointHit point, Offset global) {
    final start = anchor.unitStart;
    final end = anchor.unitEnd;
    if (start == null || end == null) return;
    final sticky = _stickyLineEdge(anchor.line, point, global);
    if (sticky == null) anchor.line = _lineBand(point);
    final raw = sticky ?? _focusEdge(point, anchor: start.edge);
    final afterStart = document.compare(raw, start.edge);
    final afterEnd = document.compare(raw, end.edge);
    if (afterStart == null || afterEnd == null) return;
    final participant = raw.member.participant!;
    final length = participant.selectionTextLength;
    if (afterEnd > 0) {
      final word = _normalized(participant.selectionWordBoundaryAt(raw.offset), length);
      final character = word != null && _isCjkRun(participant, word);
      var offset = character
          ? _adjacentCharacterOffset(participant, raw.offset, forward: true)
          : (word?.end ?? raw.offset);
      if (identical(raw.member, start.member) && offset <= start.offset) {
        offset = _adjacentCharacterOffset(participant, start.offset, forward: true);
      }
      document.setEdges(start.edge, (member: raw.member, offset: math.min(offset, length)), atomicScopes: true);
    } else if (afterStart < 0) {
      if (point.vertical > 0 &&
          raw.offset == length &&
          (document.compare(raw, end.edge) ?? 0) < 0 &&
          !identical(raw.member, end.member)) {
        return;
      }
      final word = _normalized(participant.selectionWordBoundaryAt(raw.offset), length);
      final character = word != null && _isCjkRun(participant, word);
      var offset = character
          ? (_characterBoundary(participant).getLeadingTextBoundaryAt(raw.offset) ?? 0)
          : (word?.start ?? raw.offset);
      if (identical(raw.member, end.member) && offset >= end.offset) {
        offset = _adjacentCharacterOffset(participant, end.offset, forward: false);
      }
      document.setEdges(end.edge, (member: raw.member, offset: math.max(offset, 0)), atomicScopes: true);
    } else {
      document.setEdges(start.edge, end.edge, atomicScopes: true);
    }
  }

  /// 落点所在行带；不在成员行带内（块间空白、原子内容）时为 null。
  static ({SelectionParticipant participant, double top, double bottom})? _lineBand(SelectionPointHit? point) {
    if (point == null || point.vertical != 0 || point.participant.selectionIsAtomic) return null;
    final line = point.participant.selectionLineGeometryAt(point.offset);
    if (line == null || line.lineHeight <= 0) return null;
    final top = line.lineTop;
    final bottom = line.lineTop + line.lineHeight;
    if (point.local.dy < top || point.local.dy > bottom) return null;
    return (participant: point.participant, top: top, bottom: bottom);
  }

  /// AOSP `getCurrentLineAdjustedForSlop`：落点离开上一行带但未超出缓冲（半行高，限制在
  /// 8–45 逻辑像素）时，仍按上一行的同一横坐标取点。
  SelectionEndpoint? _stickyLineEdge(
    ({SelectionParticipant participant, double top, double bottom})? line,
    SelectionPointHit point,
    Offset global,
  ) {
    if (line == null) return null;
    final participant = line.participant;
    if (!participant.attached || _registry.memberOf(participant) == null) return null;
    final local = identical(point.participant, participant) ? point.local : participant.box.globalToLocal(global);
    if (local.dy >= line.top && local.dy <= line.bottom) return null;
    final slop = ((line.bottom - line.top) / 2).clamp(_lineSlopMin, _lineSlopMax);
    if (local.dy < line.top - slop || local.dy > line.bottom + slop) return null;
    final offset = participant.selectionOffsetForLocalPosition(Offset(local.dx, (line.top + line.bottom) / 2));
    return document.endpointOf(participant, offset.clamp(0, participant.selectionTextLength));
  }

  static const double _lineSlopMin = 8;
  static const double _lineSlopMax = 45;

  /// 命中位置的单位范围：`userSelect: all` 作用域整体，否则词或段。
  (SelectionEndpoint, SelectionEndpoint)? _unitRange(
    SelectionPointHit point,
    SelectionUnit unit, {
    required bool touch,
  }) {
    final participant = point.participant;
    final scope = document.atomicScopeWindow(_registry.indexOf(participant));
    if (scope != null) {
      if (unit == SelectionUnit.paragraph && !touch) return null;
      final ordered = _registry.ordered;
      final first = ordered[scope.$1];
      final last = ordered[scope.$2];
      return (document.endpointOf(first, 0)!, document.endpointOf(last, last.selectionTextLength)!);
    }
    final length = participant.selectionTextLength;
    var range = participant.selectionIsAtomic
        ? TextRange(start: 0, end: length)
        : unit == SelectionUnit.paragraph
        ? participant.selectionParagraphBoundaryAt(point.offset)
        : _tapWord(participant, point.offset, point.local);
    // 触摸长按在连续 CJK 上只选按下的字，后续拖动逐字推进。
    if (touch && unit == SelectionUnit.word && _isCjkRun(participant, range)) {
      final offset = point.offset.clamp(range.start, range.end - 1);
      range = _characterBoundary(participant).getTextBoundaryAt(offset);
    }
    final start = range.start.clamp(0, length);
    final end = range.end.clamp(start, length);
    return (document.endpointOf(participant, start)!, document.endpointOf(participant, end)!);
  }

  /// 词选时把 caret 在词边界上的歧义解析为「包含点击字符的那个词」。
  TextRange _tapWord(SelectionParticipant participant, int offset, Offset local) {
    final word = participant.selectionWordBoundaryAt(offset);
    if (word.isCollapsed || word.start != offset || offset <= 0) return word;
    final previous = participant.selectionWordBoundaryAt(offset - 1);
    if (previous.isCollapsed || previous.end != offset) return word;
    final safe = _normalized(previous, participant.selectionTextLength);
    if (safe == null) return word;
    final rects = participant.selectionPaintRectsForRange(safe);
    if (rects.isNotEmpty && !rects.any((rect) => rect.inflate(SelectionResolver._edgeTolerance).contains(local))) {
      return word;
    }
    return previous;
  }

  static TextRange? _normalized(TextRange range, int length) {
    if (!range.isValid) return null;
    final start = range.start.clamp(0, length);
    final end = range.end.clamp(0, length);
    return start < end ? TextRange(start: start, end: end) : null;
  }

  static bool _isCjkRun(SelectionParticipant participant, TextRange range) {
    if (participant.selectionIsAtomic || !range.isValid || range.isCollapsed) return false;
    final text = participant.selectionTextForRange(range);
    return CjkRun.matches(text, TextRange(start: 0, end: text.length));
  }

  static CharacterBoundary _characterBoundary(SelectionParticipant participant) {
    return participant.selectionContent?.selectionCharacterBoundary ??
        CharacterBoundary(participant.selectionTextForRange(TextRange(start: 0, end: participant.selectionTextLength)));
  }

  static int _adjacentCharacterOffset(SelectionParticipant participant, int offset, {required bool forward}) {
    if (participant.selectionIsAtomic) return forward ? participant.selectionTextLength : 0;
    final boundary = _characterBoundary(participant);
    return forward
        ? boundary.getTrailingTextBoundaryAt(offset) ?? participant.selectionTextLength
        : boundary.getLeadingTextBoundaryAt(offset - 1) ?? 0;
  }

  /// 活动端：独立输入框内只能停在进入的一侧，拖过控件才把整个值纳入选区。
  SelectionEndpoint _focusEdge(SelectionPointHit point, {SelectionEndpoint? anchor}) {
    final participant = point.participant;
    final edge = document.endpointOf(participant, point.offset)!;
    if (!participant.selectionIsAtomic || !point.inside) return edge;
    final fixed = anchor ?? document.anchor;
    final before = fixed != null && (document.compare(fixed, (member: edge.member, offset: 0)) ?? -1) <= 0;
    return (member: edge.member, offset: before || fixed == null ? 0 : participant.selectionTextLength);
  }

  @override
  Object? prepareHandle(SelectionHandleSide side) {
    _DocumentPosition? fixed;
    root._dispatchWith(() {
      final edges = document.orderedEdges();
      if (edges == null) return;
      final start = side == SelectionHandleSide.start;
      // 会话内被拖端 = focus，固定端 = anchor；越过固定端时首尾自然换位。
      document.setEdges(start ? edges.$2 : edges.$1, start ? edges.$1 : edges.$2);
      fixed = _capture(document.anchor);
    });
    final captured = fixed;
    return captured == null ? null : _DocumentHandleAnchor(captured);
  }

  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(Object anchor, SelectionHandleSide side, Offset global) {
    if (!attached || anchor is! _DocumentHandleAnchor) return (changed: false, side: side);
    final point = _resolveDragPoint(global);
    if (point == null) return (changed: false, side: side);
    final fixed = anchor.fixed.edge;
    final focus = document.focus ?? fixed;
    final raw = _focusEdge(point, anchor: fixed);
    // 向上拖到上一段末尾的空白处时，手指仍在该段下方，不把上一段拉进选区。
    if (point.vertical > 0 &&
        raw.offset == raw.member.length &&
        (document.compare(raw, fixed) ?? 0) < 0 &&
        !identical(raw.member, fixed.member)) {
      return (changed: false, side: _sideOf(focus, fixed));
    }
    final previous = anchor.lastRaw;
    anchor.lastRaw = raw;
    final resolved = _minOneChar(_wordSnapped(raw, fixed, focus, previous), fixed, focus);
    final changed = resolved != focus || document.anchor != fixed;
    if (changed) root._dispatchWith(() => document.setEdges(fixed, resolved));
    return (changed: changed, side: _sideOf(resolved, fixed));
  }

  SelectionHandleSide _sideOf(SelectionEndpoint moving, SelectionEndpoint fixed) =>
      (document.compare(moving, fixed) ?? 1) < 0 ? SelectionHandleSide.start : SelectionHandleSide.end;

  /// 句柄词吸附（方向滞回）：扩大且命中落在词内部时吸词远端，缩小与同成员内回退按字符。
  SelectionEndpoint _wordSnapped(
    SelectionEndpoint raw,
    SelectionEndpoint fixed,
    SelectionEndpoint focus,
    SelectionEndpoint? previous,
  ) {
    final hitVsFixed = document.compare(raw, fixed);
    if (hitVsFixed == null || hitVsFixed == 0) return raw;
    final actsAsStart = hitVsFixed < 0;
    final hitVsReference = document.compare(raw, previous ?? focus);
    if (hitVsReference == null) return raw;
    if (hitVsReference == 0 && previous != null) return focus;
    final expanding = actsAsStart ? hitVsReference < 0 : hitVsReference > 0;
    final participant = raw.member.participant!;
    if (identical(raw.member, focus.member) && !expanding) return raw;
    final word = _normalized(participant.selectionWordBoundaryAt(raw.offset), participant.selectionTextLength);
    if (word == null || _isCjkRun(participant, word)) return raw;
    if (raw.offset <= word.start || raw.offset >= word.end) return raw;
    return (member: raw.member, offset: actsAsStart ? word.start : word.end);
  }

  /// 提案恰好落在固定端时，沿被拖端当前方向保留一个完整字素。
  SelectionEndpoint _minOneChar(SelectionEndpoint proposed, SelectionEndpoint fixed, SelectionEndpoint focus) {
    if (document.compare(proposed, fixed) != 0) return proposed;
    final participant = fixed.member.participant;
    if (participant == null) return proposed;
    final focusBeforeFixed = (document.compare(focus, fixed) ?? 0) < 0;
    final forward = fixed.offset == 0 || (fixed.offset < participant.selectionTextLength && !focusBeforeFixed);
    return (member: fixed.member, offset: _adjacentCharacterOffset(participant, fixed.offset, forward: forward));
  }

  @override
  Object? capturePosition(SelectionHandleSide side) {
    final edges = document.orderedEdges();
    return _capture(edges == null ? null : (side == SelectionHandleSide.start ? edges.$1 : edges.$2));
  }

  @override
  bool restorePosition(Object anchor, SelectionHandleSide side, Object position) {
    if (!attached || anchor is! _DocumentHandleAnchor || position is! _DocumentPosition) return false;
    if (!_valid(position) || !_valid(anchor.fixed)) return false;
    root._dispatchWith(() => document.setEdges(anchor.fixed.edge, position.edge));
    return true;
  }

  @override
  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin) {
    final hit = origin?.value;
    if (hit is _DocumentHit &&
        !root.session.isHandleDragInProgress &&
        root.session.activePointerKind != PointerDeviceKind.touch) {
      // 桌面拖选沿按下时的滚动链继续，越过源码到相邻标题也不能丢掉内层视口。
      return [
        for (final viewport in hit.viewports)
          if (viewport.attached) _scrollTarget(viewport),
      ];
    }
    final moving = document.focus?.member.scrollSource;
    final fixed = document.anchor?.member.scrollSource;
    final reference = moving ?? origin?.source ?? root;
    final anchor = fixed ?? origin?.source;
    final candidates = SelectionAutoScrollController.scrollAncestorsOf(reference);
    if (anchor == null || identical(reference, anchor)) {
      return [for (final viewport in candidates) _scrollTarget(viewport)];
    }
    // 范围跨分支时只向共同祖先接力，不能滚动固定端所在的兄弟容器。
    final allowed = SelectionAutoScrollController.scrollAncestorsOf(anchor).toSet();
    return [
      for (final viewport in candidates)
        if (allowed.contains(viewport)) _scrollTarget(viewport),
    ];
  }

  SelectionScrollTarget _scrollTarget(ScrollViewport viewport) =>
      SelectionScrollTarget.viewport(viewport, preserveItemWindow: _registry.sliversInScope(viewport).isNotEmpty);

  @override
  void refreshGeometry() {
    // 写范围时已经同步端点。布局或滚动引起的额外校准按帧合并。
    if (attached) root._scheduleSync();
  }

  @override
  SelectionMagnifierFocus? magnifierLineGeometry(SelectionHandleSide? side) => root.magnifierLineGeometryForDrag(side);

  @override
  void clearSelection() {
    if (root.attached) {
      root._dispatchWith(document.clear);
    } else if (!root._disposed) {
      // 临时离树的文档仍可能是选区所有者，直接清除逻辑范围与离屏快照。
      document.clear();
    }
  }
}
