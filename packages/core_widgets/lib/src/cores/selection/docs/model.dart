part of 'index.dart';

/// 文档中的逻辑成员和 UTF-16 偏移，成员离屏时端点仍然有效。
typedef SelectionEndpoint = ({SelectionMember member, int offset});

/// 扫描窗口按首尾段落定位，实际端点可以在段落内任意深度的行内子树上。
typedef _Span = ({int start, int end, SelectionEndpoint head, SelectionEndpoint tail});

/// 同一段文字在成员内的范围和展开行内子项后的起点。只在混排选词、选段时收集。
typedef _Run = ({SelectionMember member, int start, int end, int base});

/// 文档持有端点与选区。普通拖选是范围，虚拟全选另外记录实际进入过视口的条目。
class SelectionDocument {
  SelectionDocument(this.registry, {required this.onScheduleRefresh}) {
    registry._document = this;
  }

  final SelectionRegistry registry;
  final VoidCallback onScheduleRefresh;

  SelectionEndpoint? _anchor;
  SelectionEndpoint? _focus;
  bool _atomicScopes = false;
  RenderObject? _allScope;
  final Set<SelectionMember> _allVirtual = HashSet.identity();
  final Set<Listenable> _allScrollDependencies = HashSet.identity();
  final Map<SelectionMember, TextRange> _selected = HashMap.identity();
  final Map<SelectionParticipant, ({TextRange range, bool trailingBreak})> _ranges = HashMap.identity();
  final Map<SelectionParticipant, SelectionMember> _removed = HashMap.identity();
  final Set<SelectionMember> _replaced = HashSet.identity();
  List<SelectionMember> _lastOrder = const [];
  SelectionMember? _lastAnchor;
  SelectionMember? _lastFocus;
  _Span? _span;
  int _spanRevision = -1;
  bool _stale = false;
  bool _textRefreshPending = false;
  int _revision = 0;
  bool _removedCleanupScheduled = false;

  @visibleForTesting
  int debugNotifyCount = 0;

  @visibleForTesting
  int debugTextAggregationCount = 0;

  SelectionEndpoint? get anchor => _allScope == null ? _anchor : orderedEdges()?.$1;
  SelectionEndpoint? get focus => _allScope == null ? _focus : orderedEdges()?.$2;

  bool get hasState => _anchor != null || _allScope != null;

  bool get hasSelection {
    refresh();
    return _selected.isNotEmpty;
  }

  int get revision => _revision;

  SelectionEndpoint? endpointOf(SelectionParticipant participant, int offset) {
    final member = registry.memberOf(participant);
    return member == null ? null : (member: member, offset: offset);
  }

  /// 切换到连续选区，并停止全选模式下自动收集新进入视口的条目。
  void setEdges(SelectionEndpoint anchor, SelectionEndpoint focus, {bool atomicScopes = false}) {
    final wasAll = _allScope != null;
    _finishSelectAll();
    _replaced.clear();
    _anchor = anchor;
    _focus = focus;
    _atomicScopes = atomicScopes;
    _broadcast(full: wasAll);
  }

  void setFocus(SelectionEndpoint focus) {
    if (_allScope != null || _anchor == null) {
      setEdges(anchor ?? focus, focus);
      return;
    }
    _focus = focus;
    _broadcast();
  }

  void selectAll(RenderObject? scope) {
    _allScope = scope ?? registry.root;
    _allVirtual.clear();
    _extendVirtualSelection();
    _syncAllScrollDependencies();
    _replaced.clear();
    _atomicScopes = false;
    final ordered = registry.entries;
    final window = registry.windowOf(_allScope!);
    _anchor = null;
    _focus = null;
    if (window != null) {
      int? lastIndex;
      for (var index = window.$1; index < window.$2; index++) {
        final member = ordered[index];
        if (member.segment != null && !_allVirtual.contains(member)) continue;
        _anchor ??= (member: member, offset: 0);
        lastIndex = index;
      }
      if (lastIndex != null) {
        // 前序最后一个成员可能是段中的占位子项，不能截掉它后面的正文。
        final last = ordered[registry._paragraphStart(lastIndex, lowerBound: window.$1)];
        _focus = (member: last, offset: last.length);
      }
    }
    _broadcast(full: true);
  }

  void _finishSelectAll() {
    _allScope = null;
    _allVirtual.clear();
    for (final dependency in _allScrollDependencies) {
      dependency.removeListener(onScheduleRefresh);
    }
    _allScrollDependencies.clear();
  }

  void clear() {
    if (!hasState && _selected.isEmpty) return;
    _finishSelectAll();
    _anchor = null;
    _focus = null;
    _atomicScopes = false;
    _replaced.clear();
    _broadcast(full: true);
  }

  int? compare(SelectionEndpoint a, SelectionEndpoint b) {
    final left = registry.orderOf(a.member);
    final right = registry.orderOf(b.member);
    if (left < 0 || right < 0) return null;
    if (left == right) return a.offset.compareTo(b.offset);
    // 父段落的前半段在行内组件之前，后半段在它之后；兄弟之间仍按树序。
    if (a.member._slotOf(b.member) case final offset?) return a.offset <= offset ? -1 : 1;
    if (b.member._slotOf(a.member) case final offset?) return b.offset <= offset ? 1 : -1;
    return left.compareTo(right);
  }

  (SelectionEndpoint, SelectionEndpoint)? orderedEdges() {
    refresh();
    if (_selected.isEmpty) return null;
    final ordered = registry.entries;
    if (_allScope != null) {
      final first = ordered.firstWhere(_selected.containsKey);
      final index = ordered.lastIndexWhere(_selected.containsKey);
      final lowerBound = registry.windowOf(_allScope!)?.$1 ?? 0;
      final paragraph = ordered[registry._paragraphStart(index, lowerBound: lowerBound)];
      final last = _selected.containsKey(paragraph) ? paragraph : ordered[index];
      return ((member: first, offset: _selected[first]!.start), (member: last, offset: _selected[last]!.end));
    }
    final span = _span;
    if (span == null) return null;
    return (span.head, span.tail);
  }

  TextRange? rangeOf(SelectionParticipant participant) => _ranges[participant]?.range;

  /// 是否跨过成员末尾的段落换行，不把标记宽度计入文本范围。
  bool includesTrailingBreakOf(SelectionParticipant participant) => _ranges[participant]?.trailingBreak ?? false;

  /// 返回成员或文档序是否变化；祖先状态变化引起的原样重复登记返回 false。
  bool add(SelectionParticipant participant) {
    final changed = registry.add(participant, reattached: _removed.remove(participant));
    if (changed || registry._dirty) orderChanged();
    return changed;
  }

  /// 返回成员是否确实从文档撤下。
  bool remove(SelectionParticipant participant) {
    final member = registry.remove(participant);
    if (member == null) return false;
    if (member.segment == null) {
      _removed[participant] = member;
      _scheduleRemovedCleanup();
    }
    if (_ranges.remove(participant) != null) {
      // 即使重挂后成员顺序没变，所属的内层作用域也可能不同。
      _revision++;
      participant.didChangeSelectionRange();
    }
    if (tracks(member)) _markStale();
    return true;
  }

  /// 回收前捕获原内容。范围可能在离屏时扩展到同一成员的其他偏移，因此保存正文而非当前切片。
  void unbind(SelectionMember member, SelectionParticipant participant) {
    if (tracks(member)) {
      final content = participant.selectionContent;
      member.snapshot = content?.captureSelectionText();
      member._sourceSnapshot = content?.captureSelectionSource();
    }
    if (_ranges.remove(participant) != null) participant.didChangeSelectionRange();
  }

  bool tracks(SelectionMember member) =>
      _selected.containsKey(member) || identical(_anchor?.member, member) || identical(_focus?.member, member);

  void _scheduleRemovedCleanup() {
    if (_removedCleanupScheduled) return;
    _removedCleanupScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _removedCleanupScheduled = false;
      _removed.clear();
    });
  }

  bool contentChanged(SelectionParticipant participant, {required bool replaced}) {
    // 换绑已经先取消旧记录，绑定通知里同步变更的内容不属于旧选择。
    final member = registry.lastMemberOf(participant);
    if (member == null) return false;
    // 子盒可以不变而前导文字变长，原来的行内插入点不再可靠。
    if (participant.selectionContent?.selectionPlaceholderOffsets != null) registry.invalidate();
    if (replaced || !participant.selectionIsAtomic) member.contentRevision++;
    final holdsEdge = identical(_anchor?.member, member) || identical(_focus?.member, member);
    if (!holdsEdge && !_selected.containsKey(member)) return false;
    if (replaced && holdsEdge) {
      _anchor = null;
      _focus = null;
      _finishSelectAll();
    } else if (replaced) {
      _replaced.add(member);
    }
    _revision++;
    _markStale();
    return true;
  }

  /// 对应 DOM 中从 0 开始替换一整个 Text 节点。两端分别处理，不改变文档顺序。
  /// 全选的边界在整块内容外，末端一直跟随最后一个成员的新长度。
  bool _resetTextOffsets(SelectionMember member) {
    final anchor = identical(_anchor?.member, member);
    final focus = identical(_focus?.member, member);
    if (anchor) _anchor = (member: member, offset: 0);
    if (focus) _focus = (member: member, offset: _allScope == null ? 0 : member.length);
    return _allScope == null && (anchor || focus);
  }

  /// 返回是否触及手势端点；只替换中段时，鼠标和句柄仍可按原锚点继续拖选。
  bool _textReplaced(SelectionMember member) {
    member.contentRevision++;
    if (!hasState) return false;
    final endpoint = _resetTextOffsets(member);
    // 空串没有非空范围，但恢复显示后仍应回到原来的连续选区中。
    if (!endpoint && !tracks(member) && !_allVirtual.contains(member)) {
      final span = _span;
      final index = registry._order[member];
      if (span == null || index == null || index < span.start || index >= registry._afterParagraph(span.end)) {
        return false;
      }
    }
    _revision++;
    _markStale();
    // 解析结果在帧头成批提交。每份文档只重算一次，避免新字形首帧仍绘制旧范围；
    // 可见条目的收集、几何和控制器通知仍在布局后进行。
    if (!_textRefreshPending && SchedulerBinding.instance.schedulerPhase == SchedulerPhase.transientCallbacks) {
      _textRefreshPending = true;
      scheduleMicrotask(() {
        _textRefreshPending = false;
        if (registry.root.attached) refresh();
      });
    }
    return endpoint;
  }

  /// 离屏成员没有引擎或订阅；策略切换只回退已选中的译文，不解析离屏内容。
  bool _restoreTextSnapshots() {
    if (!hasState) return false;
    var endpoint = false;
    for (final member in _lastOrder) {
      final source = member._sourceSnapshot;
      if (source == null || member.participant != null) continue;
      member.snapshot = source;
      member._sourceSnapshot = null;
      if (_textReplaced(member)) endpoint = true;
    }
    return endpoint;
  }

  /// 滚回时可能已换成另一种译文。必须在计算范围之前校准端点，不能按旧偏移切新文字。
  void _reconcileTextEdge(SelectionMember member) {
    final snapshot = member.snapshot;
    final participant = member.participant;
    if (snapshot == null || participant == null) return;
    if (member._sourceSnapshot == null && participant.selectionContent?.captureSelectionSource() == null) return;
    final full = TextRange(start: 0, end: snapshot.length);
    if (snapshot.length != member.length || snapshot.textForRange(full) != participant.selectionTextForRange(full)) {
      _resetTextOffsets(member);
    }
  }

  void invalidateOrder() {
    registry.invalidate();
    orderChanged();
  }

  void orderChanged() {
    if (hasState || _selected.isNotEmpty) _markStale();
  }

  void _markStale() {
    _stale = true;
    onScheduleRefresh();
  }

  void refresh() {
    if (_stale) _broadcast(full: true);
  }

  /// 在视口完成布局后才吸收可见条目，避免滚动目标偏移已变而旧缓存窗口还未更新的过渡状态。
  void refreshAfterLayout() {
    final scope = _allScope;
    if (scope is RenderSelectionView &&
        !identical(scope, registry.root) &&
        (!scope.attached || !scope.selectionEnabled || !identical(scope._host, registry.root))) {
      clear();
      return;
    }
    if (_extendVirtualSelection()) _stale = true;
    if (scope != null) _syncAllScrollDependencies();
    refresh();
  }

  bool _extendVirtualSelection() {
    final scope = _allScope;
    if (scope == null) return false;
    var changed = false;
    for (final member in registry.visibleVirtualMembers(scope)) {
      changed = _allVirtual.add(member) || changed;
    }
    return changed;
  }

  void _syncAllScrollDependencies() {
    final scope = _allScope;
    if (scope == null) return;
    // 首次全选可能没有端点（例如整个内层视口都在外层视口之外），仍要跟随祖先滚动。
    final next = HashSet<Listenable>.identity();
    for (final segment in registry.segmentsInScope(scope)) {
      next.addAll(selectionScrollDependencies(segment));
    }
    _allScrollDependencies.removeWhere((previous) {
      if (next.remove(previous)) return false;
      previous.removeListener(onScheduleRefresh);
      return true;
    });
    for (final dependency in next) {
      _allScrollDependencies.add(dependency);
      dependency.addListener(onScheduleRefresh);
    }
  }

  String? selectedText([RenderObject? scope]) {
    debugTextAggregationCount++;
    refresh();
    if (_selected.isEmpty) return null;
    final ordered = registry.entries;
    var window = registry.windowOf(scope ?? registry.root);
    if (window == null) return null;
    // 普通拖选只读作用域内的选区。虚拟全选会收集原端点之外的新可见项。
    if (_span case final span? when _allScope == null && !_stale && _spanRevision == registry.revision) {
      window = (math.max(window.$1, span.start), math.min(window.$2, registry._afterParagraph(span.end)));
    }
    final span = _allScope == null ? _span : null;
    var paragraph = false;
    List<String>? parts;
    for (var index = window.$1; index < window.$2;) {
      final member = ordered[index];
      final range = _selected[member];
      final tail = span?.end == index;
      final String? text;
      if (index + 1 < window.$2 && ordered[index + 1]._inline?.parent == member) {
        (index, text) = _readParagraph(index, window.$2);
      } else {
        text = range == null ? null : member.textForRange(range);
        index++;
      }
      // 端点恰好在段首 / 段尾时仍跨过了分隔符。内层作用域不带走外部的换行。
      if (text == null && !(tail && parts != null && span!.tail.offset == 0)) continue;
      if (range?.isCollapsed == true && index == window.$2) continue;
      parts ??= [];
      if (text == '' && range?.isCollapsed != true) continue;
      if (paragraph) parts.add('');
      parts.add(text ?? '');
      paragraph = member._paragraph;
    }
    return parts?.join('\n');
  }

  /// 复制和取词共用占位顺序。传入 [runs] 时读完整段落并保留到局部偏移的映射。
  (int, String?) _readParagraph(int index, int limit, {List<_Run>? runs}) {
    final ordered = registry.entries;
    final text = StringBuffer();
    var selected = false;
    void read() {
      final member = ordered[index++];
      final range = runs == null ? _selected[member] : TextRange(start: 0, end: member.length);
      if (range != null) selected = true;
      var cursor = range?.start ?? 0;
      void appendUntil(int end) {
        if (range == null) return;
        end = math.min(end, range.end);
        if (cursor > end) return;
        runs?.add((member: member, start: cursor, end: end, base: text.length));
        if (cursor == end) return;
        final slice = TextRange(start: cursor, end: end);
        final plain = member.participant?.selectionContent?.selectionLayoutText;
        text.write(
          runs == null
              ? member.textForRange(slice)
              : plain == null
              ? '\ufffc'
              : slice.textInside(plain),
        );
      }

      int? previous;
      while (index < limit && ordered[index]._inline?.parent == member) {
        final slot = ordered[index]._inline!.offset;
        appendUntil(slot);
        if (previous == slot && (runs != null || _selected.containsKey(ordered[index]))) text.writeln();
        final before = text.length;
        read();
        if (text.length > before) previous = slot;
        cursor = math.max(cursor, slot + 1);
      }
      appendUntil(range?.end ?? 0);
    }

    read();
    return (index, selected ? text.toString() : null);
  }

  /// 只展开落点所在的混排段。普通拖选仍按原来的局部端点增量更新，不拼接全文。
  ({String text, int offset, SelectionEndpoint Function(int) at})? _inlineText(SelectionEndpoint edge) {
    final ordered = registry.entries;
    final first = registry._paragraphStart(registry.orderOf(edge.member));
    final limit = registry._afterParagraph(first);
    if (limit == first + 1) return null;
    final runs = <_Run>[];
    final text = _readParagraph(first, limit, runs: runs).$2!;
    final hit = runs.where((r) => r.member == edge.member && r.start <= edge.offset && edge.offset <= r.end).lastOrNull;
    if (hit == null) return null;
    SelectionEndpoint at(int offset) {
      if (offset == 0) return (member: ordered[first], offset: 0);
      if (offset == text.length) return (member: ordered[first], offset: ordered[first].length);
      final run = runs.lastWhere((r) => r.base <= offset);
      return (member: run.member, offset: math.min(run.end, run.start + offset - run.base));
    }

    return (text: text, offset: hit.base + edge.offset - hit.start, at: at);
  }

  /// 越过段间分隔符，跳过整棵行内子树。返回相邻段落朝向当前段的边界。
  SelectionEndpoint? _adjacentParagraph(SelectionMember member, {required bool forward}) {
    final first = registry._paragraphStart(registry.orderOf(member));
    if (!forward && first == 0) return null;
    final next = forward ? registry._afterParagraph(first) : registry._paragraphStart(first - 1);
    if (next == registry.entries.length) return null;
    final target = registry.entries[next];
    return (member: target, offset: forward ? 0 : target.length);
  }

  /// [index] 所在原子作用域在已挂载成员中的闭区间。
  (int, int)? atomicScopeWindow(int index) {
    final ordered = registry.ordered;
    if (index < 0 || index >= ordered.length) return null;
    final scope = ordered[index].userSelectAllScopeRoot;
    if (scope == null) return null;
    var first = index;
    while (first > 0 && identical(ordered[first - 1].userSelectAllScopeRoot, scope)) {
      first--;
    }
    var last = index;
    while (last < ordered.length - 1 && identical(ordered[last + 1].userSelectAllScopeRoot, scope)) {
      last++;
    }
    // 作用域窗口使用挂载序号而非含离屏快照的文档序号，末端须回到域内最外层段落。
    for (var slot = registry.lastMemberOf(ordered[last])?._inline; slot != null; slot = slot.parent._inline) {
      final parent = slot.parent.participant;
      if (parent == null) break;
      final parentIndex = registry.indexOf(parent);
      if (parentIndex < first) break;
      last = parentIndex;
    }
    return (first, last);
  }

  void _reconcileEdges() {
    final anchor = _anchor;
    final focus = _focus;
    if (anchor == null || focus == null) return;
    final anchorGone = registry.orderOf(anchor.member) < 0;
    final focusGone = registry.orderOf(focus.member) < 0;
    if (!anchorGone && !focusGone) return;
    _anchor = anchorGone ? _neighbor(anchor.member, toward: focus.member) : anchor;
    _focus = focusGone ? _neighbor(focus.member, toward: anchor.member) : focus;
    if (_anchor == null || _focus == null) {
      _anchor = null;
      _focus = null;
    }
  }

  SelectionEndpoint? _neighbor(SelectionMember member, {required SelectionMember toward}) {
    final from = _lastOrder.indexOf(member);
    final to = _lastOrder.indexOf(toward);
    if (from < 0 || to < 0 || from == to) return null;
    final step = to > from ? 1 : -1;
    for (var index = from + step; ; index += step) {
      final candidate = _lastOrder[index];
      if (registry.orderOf(candidate) >= 0) {
        return (member: candidate, offset: step > 0 ? 0 : candidate.length);
      }
      if (index == to) return null;
    }
  }

  _Span? _computeSpan() {
    final anchor = _anchor;
    final focus = _focus;
    if (anchor == null || focus == null) return null;
    final order = compare(anchor, focus);
    if (order == null) return null;
    var (head, tail) = order <= 0 ? (anchor, focus) : (focus, anchor);
    if (_atomicScopes) {
      head = _atomicEdge(head, start: true) ?? head;
      tail = _atomicEdge(tail, start: false) ?? tail;
    }
    return (
      start: registry._paragraphStart(registry.orderOf(head.member)),
      end: registry._paragraphStart(registry.orderOf(tail.member)),
      head: head,
      tail: tail,
    );
  }

  /// 单击直接整选；跨段范围仅触及作用域外沿（例如上一段的换行）时不扩展。
  SelectionEndpoint? _atomicEdge(SelectionEndpoint point, {required bool start}) {
    final participant = point.member.participant;
    if (participant == null || participant.userSelectAllScopeRoot == null) return null;
    final index = registry.indexOf(participant);
    final window = atomicScopeWindow(index);
    if (window == null) return null;
    if (_anchor != _focus &&
        index == (start ? window.$2 : window.$1) &&
        point.offset == (start ? point.member.length : 0)) {
      return null;
    }
    final edge = registry.ordered[start ? window.$1 : window.$2];
    return endpointOf(edge, start ? 0 : edge.selectionTextLength);
  }

  TextRange? _rangeAt(_Span? span, int index, SelectionMember member) {
    if (index < 0 || _replaced.contains(member)) return null;
    final length = member.length;
    if (_allScope != null && member.segment != null) {
      return length > 0 && _allVirtual.contains(member) ? TextRange(start: 0, end: length) : null;
    }
    if (span == null || index < span.start) return null;
    final paragraph = registry._paragraphStart(index);
    if (paragraph > span.end) return null;
    final start = paragraph == span.start ? _project(span.head, member, index, start: true) : 0;
    final end = paragraph == span.end ? _project(span.tail, member, index, start: false) : length;
    // 只选段落分隔符时，前段保留一个零宽范围来承载换行标记。
    if (index == span.start && index < span.end && length > 0 && start == length) return .collapsed(length);
    return start < end ? TextRange(start: start, end: end) : null;
  }

  /// 把同一段中的端点投影到成员的局部偏移。端点落在子文字内部时，父段只选到占位边界，
  /// 子成员自己处理局部范围；父段越过整个占位时，子成员同步全选。
  int _project(SelectionEndpoint edge, SelectionMember member, int index, {required bool start}) {
    if (identical(edge.member, member)) return edge.offset.clamp(0, member.length);
    if (member._slotOf(edge.member) case final slot?) return start ? slot + 1 : slot;
    if (edge.member._slotOf(member) case final slot?) return edge.offset <= slot ? 0 : member.length;
    return registry.orderOf(edge.member) < index ? 0 : member.length;
  }

  /// 文档序稳定的连续拖动只检查两端扫过的成员。结构变化时按完整文档序合并挂载与离屏范围。
  void _broadcast({bool full = false}) {
    final ordered = registry.entries;
    final orderRevision = registry.revision;
    _reconcileEdges();
    if (_anchor case final anchor?) _reconcileTextEdge(anchor.member);
    if (_focus case final focus? when !identical(focus.member, _anchor?.member)) _reconcileTextEdge(focus.member);
    final previous = _span;
    final next = _computeSpan();
    final windowed =
        !full && !_stale && _allScope == null && previous != null && next != null && _spanRevision == orderRevision;
    final previousOrder = _spanRevision != orderRevision && _selected.isNotEmpty
        ? _lastOrder.where(_selected.containsKey).toList()
        : null;
    _span = next;
    _spanRevision = orderRevision;
    _lastOrder = ordered;
    _stale = false;

    var selectionChanged = false;
    final changed = <SelectionParticipant>[];
    final retired = <SelectionMember>[?_lastAnchor, ?_lastFocus];
    _lastAnchor = _anchor?.member;
    _lastFocus = _focus?.member;
    void apply(SelectionMember member, TextRange? range) {
      if (_selected[member] != range) {
        if (range == null) {
          _selected.remove(member);
          if (member.snapshot != null) retired.add(member);
        } else {
          _selected[member] = range;
        }
        selectionChanged = true;
      }
      final participant = member.participant;
      if (participant == null) return;
      final snapshot = member.snapshot;
      if (snapshot != null) {
        member._discardSnapshot();
        if (range != null &&
            (snapshot.length != member.length ||
                snapshot.textForRange(range) != participant.selectionTextForRange(range))) {
          member.contentRevision++;
          selectionChanged = true;
        }
      }
      // 段落换行变化时，当前成员的字符范围可能不变，仍要通知重绘。
      final paintRange = range == null
          ? null
          : (
              range: range,
              trailingBreak:
                  next != null &&
                  member._inline == null &&
                  registry.orderOf(member) < next.end &&
                  range.end == member.length,
            );
      if (_ranges[participant] == paintRange) return;
      if (_ranges[participant]?.trailingBreak != paintRange?.trailingBreak) selectionChanged = true;
      if (paintRange == null) {
        _ranges.remove(participant);
      } else {
        _ranges[participant] = paintRange;
      }
      changed.add(participant);
    }

    if (windowed) {
      void sweep(int a, int b) {
        final limit = registry._afterParagraph(math.max(a, b));
        for (var index = math.min(a, b); index < limit; index++) {
          apply(ordered[index], _rangeAt(next, index, ordered[index]));
        }
      }

      sweep(previous.start, next.start);
      sweep(previous.end, next.end);
    } else {
      final candidates = LinkedHashSet<SelectionMember>.identity()..addAll(_selected.keys);
      if (next != null) candidates.addAll(ordered.getRange(next.start, registry._afterParagraph(next.end)));
      if (_allScope != null) candidates.addAll(_allVirtual);
      for (final member in candidates) {
        apply(member, _rangeAt(next, registry.orderOf(member), member));
      }
      // 重绑或卸下的渲染对象不能继续读取上一轮范围。
      for (final participant in _ranges.keys.toList(growable: false)) {
        final member = registry.lastMemberOf(participant);
        if (member != null && _selected.containsKey(member)) continue;
        _ranges.remove(participant);
        changed.add(participant);
      }
      if (previousOrder != null && !selectionChanged) {
        selectionChanged = !listEquals(previousOrder, ordered.where(_selected.containsKey).toList());
      }
      _allVirtual.removeWhere((member) => registry.orderOf(member) < 0);
      _replaced.removeWhere((member) => registry.orderOf(member) < 0);
    }

    registry.discardSnapshots(retired);
    if (selectionChanged) _revision++;
    debugNotifyCount += changed.length;
    for (final participant in changed) {
      participant.didChangeSelectionRange();
    }
  }
}
