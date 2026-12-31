part of 'index.dart';

/// 只记录逻辑成员，不持有子盒；虚拟条目离屏后仍按原占位位置复制。
typedef _InlineSlot = ({SelectionMember parent, int offset});

/// 逻辑成员身份。常驻成员沿用渲染对象的身份，虚拟成员沿用区段、条目序号和条目内前序位置。
class SelectionMember {
  SelectionMember(this.participant) : segment = null, index = -1;
  SelectionMember.virtual(this.segment, this.index);

  final RenderVirtualItems? segment;
  int index;
  SelectionParticipant? participant;
  SelectionTextSnapshot? snapshot;
  SelectionTextSnapshot? _sourceSnapshot;
  _InlineSlot? _inline;
  bool _paragraph = false;
  int contentRevision = 0;

  /// [other] 在本段落中的直属占位；支持 WidgetSpan 内继续嵌套富文本。
  int? _slotOf(SelectionMember other) {
    for (var slot = other._inline; slot != null; slot = slot.parent._inline) {
      if (identical(slot.parent, this)) return slot.offset;
    }
    return null;
  }

  int get length => participant?.selectionTextLength ?? snapshot?.length ?? 0;
  RenderObject? get scrollSource => participant?.selectionScrollSource ?? segment;

  String textForRange(TextRange range) =>
      participant?.selectionTextForRange(range) ?? snapshot?.textForRange(range) ?? '';

  void _discardSnapshot() {
    snapshot = null;
    _sourceSnapshot = null;
  }
}

/// 文档前序包含离屏选区；取点遍历只看实际挂载的分支。
class SelectionRegistry(final RenderObject root) implements VirtualSelectionObserver {
  final Set<SelectionParticipant> _members = LinkedHashSet.identity();
  final Map<RenderObject, SelectionParticipant> _byBox = HashMap.identity();
  final Map<SelectionParticipant, SelectionMember> _bindings = HashMap.identity();
  final Map<RenderVirtualItems, Map<int, List<SelectionMember>>> _virtual = HashMap.identity();
  Map<RenderBox, List<SelectionMember>> _items = HashMap.identity();
  List<SelectionParticipant> _ordered = const [];
  List<SelectionMember> _entries = const [];
  Map<SelectionMember, int> _order = HashMap.identity();
  Map<SelectionParticipant, int> _index = HashMap.identity();
  Set<RenderObject> _marks = HashSet.identity();
  final Map<RenderObject, List<RenderObject>> _children = HashMap.identity();
  final Map<RenderObject, (int, int)> _windows = HashMap.identity();
  bool _dirty = true;
  int _revision = 0;

  late final SelectionDocument _document;

  Iterable<SelectionParticipant> get members => _members;
  bool get isEmpty => _members.isEmpty;
  bool contains(SelectionParticipant participant) => _members.contains(participant);

  /// 返回成员是否新增或文档序是否失效；同一成员原样重复登记时返回 false。
  bool add(SelectionParticipant participant, {SelectionMember? reattached}) {
    final added = _members.add(participant);
    if (added) {
      _byBox[participant.box] = participant;
      if (reattached != null) _bindings[participant] = reattached..participant = participant;
      for (var node = participant.box.parent; node != null && !identical(node, root); node = node.parent) {
        if (node is RenderVirtualItems && !node.source.mountsAll && !_virtual.containsKey(node)) {
          _virtual[node] = {};
          node.addSelectionObserver(this);
        }
      }
    }
    final changed = participant.takeSelectionOrderStale() || added;
    if (changed) _dirty = true;
    return changed;
  }

  SelectionMember? remove(SelectionParticipant participant) {
    if (!_members.remove(participant)) return null;
    if (identical(_byBox[participant.box], participant)) _byBox.remove(participant.box);
    final member = _bindings.remove(participant);
    if (member != null) member.participant = null;
    _dirty = true;
    return member;
  }

  void invalidate() => _dirty = true;

  void clear() {
    for (final segment in _virtual.keys) {
      segment.removeSelectionObserver(this);
    }
    _virtual.clear();
    _items.clear();
    _bindings.clear();
    _members.clear();
    _byBox.clear();
    _ordered = const [];
    _entries = const [];
    _order.clear();
    _index.clear();
    _marks.clear();
    _children.clear();
    _windows.clear();
    _dirty = true;
  }

  SelectionParticipant? participantAt(RenderObject node) => _byBox[node];

  int get revision {
    _ensure();
    return _revision;
  }

  List<SelectionParticipant> get ordered {
    _ensure();
    return _ordered;
  }

  int indexOf(SelectionParticipant participant) {
    _ensure();
    return _index[participant] ?? -1;
  }

  List<SelectionMember> get entries {
    _ensure();
    return _entries;
  }

  int orderOf(SelectionMember member) {
    _ensure();
    return _order[member] ?? -1;
  }

  /// 登记顺序仍是渲染树前序。段落和它的所有行内成员共同占用一段连续窗口。
  int _paragraphStart(int index, {int lowerBound = 0}) {
    for (var slot = _entries[index]._inline; slot != null; slot = slot.parent._inline) {
      final parent = _order[slot.parent];
      if (parent == null || parent < lowerBound) break;
      index = parent;
    }
    return index;
  }

  int _afterParagraph(int start) {
    var end = start + 1;
    while (end < _entries.length) {
      final slot = _entries[end]._inline;
      if (slot == null || !_order.containsKey(slot.parent)) break;
      end++;
    }
    return end;
  }

  SelectionMember? memberOf(SelectionParticipant participant) {
    _ensure();
    return _bindings[participant];
  }

  SelectionMember? lastMemberOf(SelectionParticipant participant) => _bindings[participant];

  void discardSnapshots(Iterable<SelectionMember> members) {
    for (final member in members) {
      if (member.snapshot == null || _document.tracks(member)) continue;
      member._discardSnapshot();
      final rows = _virtual[member.segment];
      final row = rows?[member.index];
      // 只收回已失选条目的离屏缓存。保留仍选中成员的前序位置，重挂才能准确回绑。
      if (row != null && row.every((member) => member.participant == null && member.snapshot == null)) {
        rows!.remove(member.index);
      }
      _dirty = true;
    }
  }

  List<RenderObject> markedChildren(RenderObject node) {
    _ensure();
    return _children[node] ??= _collect(node);
  }

  bool isMarked(RenderObject node) {
    _ensure();
    return _marks.contains(node);
  }

  (int, int)? windowOf(RenderObject scope) {
    _ensure();
    return identical(scope, root) ? (0, _entries.length) : _windows[scope];
  }

  Iterable<RenderVirtualItems> segmentsInScope(RenderObject scope) =>
      _virtual.keys.where((segment) => _descendsFrom(segment, scope));

  Iterable<SelectionMember> visibleVirtualMembers(RenderObject scope) sync* {
    final window = windowOf(scope);
    if (window == null) return;
    for (final entry in _items.entries) {
      final members = entry.value;
      if (!members.any((member) => _inWindow(member, window)) || !_itemIsVisible(entry.key)) continue;
      for (final member in members) {
        if (_inWindow(member, window)) yield member;
      }
    }
  }

  bool _inWindow(SelectionMember member, (int, int) window) {
    final order = _order[member];
    return order != null && order >= window.$1 && order < window.$2;
  }

  static bool _itemIsVisible(RenderBox item) {
    // 用整条条目的实际绘制范围判断，条目只露出一部分也仍属于当前视口。
    if (!item.hasSize || selectionVisibleViewport(item, Offset.zero & item.size)?.isEmpty != false) return false;
    for (var node = item.parent; node != null; node = node.parent) {
      if (node is SelectionItemVisibility) {
        if (!(node as SelectionItemVisibility).isSelectionItemAvailable(item, visibleOnly: true)) return false;
      } else if (node is RenderViewportBase && node.hasSize) {
        final rect = MatrixUtils.transformRect(item.getTransformTo(node), Offset.zero & item.size);
        if (!rect.overlaps(Offset.zero & node.size)) return false;
      }
    }
    return true;
  }

  @override
  void selectionItemWillUnbind(RenderBox item) {
    final members = _items.remove(item);
    if (members == null) return;
    for (final member in members) {
      final participant = member.participant;
      if (participant == null) continue;
      _document.unbind(member, participant);
      _bindings.remove(participant);
      member.participant = null;
    }
    _dirty = true;
  }

  @override
  void selectionItemsWillShift(RenderVirtualItems segment, List<(int, int)> shifts) {
    final rows = _virtual[segment];
    if (rows == null) return;
    final firstChanged = shifts.map((shift) => shift.$1).reduce(math.min);
    for (final item in _items.keys.toList(growable: false)) {
      if (_items[item]!.any((member) => identical(member.segment, segment) && member.index >= firstChanged)) {
        selectionItemWillUnbind(item);
      }
    }
    final shifted = <int, List<SelectionMember>>{};
    for (final entry in rows.entries) {
      var index = entry.key;
      for (final (start, delta) in shifts) {
        if (index < start) continue;
        if (delta < 0 && index < start - delta) {
          index = -1;
          break;
        }
        index += delta;
      }
      if (index < 0) continue;
      for (final member in entry.value) {
        member.index = index;
      }
      shifted[index] = entry.value;
    }
    _virtual[segment] = shifted;
    selectionSegmentDidLayout(segment);
  }

  @override
  void selectionSegmentDidLayout(RenderVirtualItems segment) {
    _dirty = true;
    _document.orderChanged();
  }

  List<RenderObject> _collect(RenderObject node) {
    final result = <RenderObject>[];
    void add(RenderObject child) {
      if (_marks.contains(child)) result.add(child);
    }

    if (node is RenderVirtualItems && !node.source.mountsAll) {
      node.visitSelectionItems((_, child) => add(child));
    } else {
      visitSelectionChildren(node, add);
    }
    return result;
  }

  static bool _descendsFrom(RenderObject node, RenderObject ancestor) {
    for (RenderObject? parent = node; parent != null; parent = parent.parent) {
      if (identical(parent, ancestor)) return true;
    }
    return false;
  }

  bool _ownsSegment(RenderVirtualItems segment) {
    if (!segment.attached) return false;
    for (RenderObject? node = segment; node != null; node = node.parent) {
      if (identical(node, root)) return true;
      if (node is SelectionBoundary ||
          node is RenderSelectionView && (!node.selectionEnabled || !identical(node._host, root))) {
        return false;
      }
    }
    return false;
  }

  void _ensure() {
    if (!_dirty) return;
    _dirty = false;
    _children.clear();
    _windows.clear();

    final marks = HashSet<RenderObject>.identity();
    final chain = <RenderObject>[];
    void mark(RenderObject source) {
      if (!source.attached) return;
      chain.clear();
      for (RenderObject? node = source; node != null; node = node.parent) {
        if (identical(node, root) || marks.contains(node)) {
          marks.addAll(chain);
          return;
        }
        chain.add(node);
      }
    }

    for (final participant in _members) {
      mark(participant.box);
    }
    _virtual.removeWhere((segment, rows) {
      if (!_ownsSegment(segment)) {
        segment.removeSelectionObserver(this);
        return true;
      }
      if (rows.isNotEmpty) mark(segment);
      return false;
    });

    final entries = <SelectionMember>[];
    final ordered = <SelectionParticipant>[];
    final index = HashMap<SelectionParticipant, int>.identity();
    final order = HashMap<SelectionMember, int>.identity();
    final items = HashMap<RenderBox, List<SelectionMember>>.identity();
    final bindings = HashMap<SelectionParticipant, SelectionMember>.identity();
    var inlineChanged = false;
    void add(SelectionMember member) {
      order[member] = entries.length;
      entries.add(member);
      if (member.participant case final participant?) {
        // 回收后仍保留 P 与普通块的分隔语义，不持有 Widget。
        member._paragraph = DivElement.from(participant.box)?.widget is P;
        bindings[participant] = member;
        index[participant] = ordered.length;
        ordered.add(participant);
      }
    }

    void visit(RenderObject node, {_VirtualItemVisit? item, _InlineSlot? inline}) {
      final start = entries.length;
      List<int>? offsets;
      if (_byBox[node] case final participant?) {
        if (item == null) {
          final previous = _bindings[participant];
          add(previous ?? SelectionMember(participant));
        } else {
          final ordinal = item.members.length;
          final member = ordinal < item.previous.length
              ? item.previous[ordinal]
              : SelectionMember.virtual(item.segment, item.index);
          member.participant = participant;
          item.members.add(member);
          add(member);
        }
        if (entries[start]._inline != inline) {
          entries[start]._inline = inline;
          inlineChanged = true;
        }
        inline = null;
        offsets = participant.selectionContent?.selectionPlaceholderOffsets;
      }
      if (node is RenderVirtualItems && _virtual[node] != null) {
        final rows = _virtual[node]!;
        final active = <int, RenderBox>{};
        node.visitSelectionItems((index, child) => active[index] = child);
        // 在区段的实际树位置插入离屏条目，所以前后正文仍按文档序拼接。
        final indices = {...rows.keys, ...active.keys}.toList()..sort();
        for (final index in indices) {
          final previous = rows[index] ?? const <SelectionMember>[];
          final child = active[index];
          if (child != null) {
            final item = _VirtualItemVisit(node, index, previous);
            if (marks.contains(child)) visit(child, item: item);
            if (item.members.isEmpty) {
              rows.remove(index);
            } else {
              rows[index] = items[child] = item.members;
            }
          } else if (index < node.source.childCount &&
              previous.any((member) => member.snapshot != null && _document.tracks(member))) {
            // 同一条目可有多个成员，保留原占位以便按顺序回绑。
            for (final member in previous) {
              if (member.snapshot != null && _document.tracks(member)) add(member);
            }
          } else {
            rows.remove(index);
          }
        }
      } else {
        var slot = 0;
        node.visitChildren((child) {
          // 无选区的占位也占一个插槽；普通包装层把位置传到最近的可选后代。
          final offset = offsets?.elementAtOrNull(slot++);
          if (!marks.contains(child)) return;
          visit(child, item: item, inline: offset == null ? inline : (parent: entries[start], offset: offset));
        });
      }
      if (node is RenderSelectionView) _windows[node] = (start, entries.length);
    }

    root.visitChildren((child) {
      if (marks.contains(child)) visit(child);
    });
    // 仍挂在回收池或已经离开文档的子树不能保留渲染引用。
    for (final entry in _bindings.entries) {
      if (!identical(bindings[entry.key], entry.value) && identical(entry.value.participant, entry.key)) {
        entry.value.participant = null;
      }
    }
    _bindings
      ..clear()
      ..addAll(bindings);
    _marks = marks;
    _items = items;
    if (inlineChanged || !listEquals(entries, _entries) || !listEquals(ordered, _ordered)) _revision++;
    _entries = entries;
    _ordered = ordered;
    _order = order;
    _index = index;
  }
}

class _VirtualItemVisit(final RenderVirtualItems segment, final int index, final List<SelectionMember> previous) {
  final List<SelectionMember> members = [];
}
