part of 'items.dart';

/// 回收时保留 Element、State 和 RenderObject。新序号先通知业务，再测量内容。
class RecyclerItems extends LazyItems {
  const RecyclerItems(super.items, {super.key});

  @override
  RecyclerElement createElement() => .new(this);
}

class IndexBinding extends ChangeNotifier implements ValueListenable<int> {
  IndexBinding(this._value);

  int _value;

  @override
  int get value => _value;

  void bind(int value, {bool refresh = false}) {
    if (_value == value && !refresh) return;
    _value = value;
    notifyListeners();
  }
}

class RecyclerSlot extends Slot {
  RecyclerSlot(super.type, super.index);

  late final IndexBinding binding = .new(index);
  late final FocusNode focusNode = .new(canRequestFocus: false, skipTraversal: true);
  late final _ContentRebuilds _rebuilds = .new();

  /// 内容层在换绑时保留，父级刷新经 [_rebuilds] 让它重新调用构建器。
  Widget? content;

  /// 构建包装链时的（活跃、重绘边界）配置，不变时包装链原样保留。
  (bool, bool)? wrapping;

  void dispose() {
    binding.dispose();
    focusNode.dispose();
    _rebuilds.dispose();
  }
}

class _ContentRebuilds extends ChangeNotifier {
  void notify() => notifyListeners();
}

class RecyclerElement extends RenderObjectElement with SlotRegistry<RecyclerSlot> {
  RecyclerElement(RecyclerItems super.widget);
  int _prepared = -1;

  final Map<Object?, List<RecyclerSlot>> pool = {};
  // 独立作用域保证子树只在布局中、绑定到有效序号之后刷新，不会以过期序号重建。
  late final BuildScope _scope = .new(scheduleRebuild: _markScopeDirty);
  bool _scopeDirty = false;

  VirtualItems get _config => (widget as RecyclerItems).items;

  @override
  BuildScope get buildScope => _scope;

  @override
  int get childCount => _config.itemCount;

  Object? typeOf(int index) => _config.itemType?.call(index);

  void _markScopeDirty() {
    _scopeDirty = true;
    scheduleRelayout();
  }

  // 作用域内没有脏子树、槽位也无需更新时，条目布局不必进入 buildScope。
  void _build(VoidCallback callback) {
    owner!.buildScope(this, callback);
    _scopeDirty = false;
  }

  void _update(RecyclerSlot slot, {required bool active, int? index}) {
    final rebound = index != null && slot.index != index;
    final refresh = active && slot.generation != generation;
    if (slot.child != null && slot.active == active && !rebound && !refresh) return;
    if (!active || rebound) {
      // 绑定通知可能同步改写 Div 的文本，必须先从旧序号撤下选区。
      if (slot.box case final box?) renderObject.unbindSelectionItem(box);
      slot.focusNode.unfocus();
    }
    if (index != null) {
      slot.index = index;
      slot.binding.bind(index, refresh: refresh);
    }
    if (refresh) {
      slot.generation = generation;
      // 父级刷新只让内容层重新调用构建器，外层状态包装不随之逐层更新。
      slot._rebuilds.notify();
    }
    slot.content ??= ListenableBuilder(
      listenable: slot._rebuilds,
      builder: (context, _) => _config._recycle!(context, slot.binding),
    );
    final semanticIndex = _config.addSemanticIndexes ? slot.index : null;
    final wrapping = (active, _config.addRepaintBoundaries);
    if (slot.child != null && slot.wrapping == wrapping) {
      (slot.box! as ItemRenderBoundary).index = semanticIndex;
      return;
    }
    slot.wrapping = wrapping;
    slot.active = active;
    slot.child = updateChild(
      slot.child,
      ItemBoundary(
        index: semanticIndex,
        slot: slot,
        repaintBoundary: _config.addRepaintBoundaries,
        child: TickerMode(
          enabled: active,
          child: HeroMode(
            enabled: active,
            child: Focus(
              focusNode: slot.focusNode,
              canRequestFocus: false,
              skipTraversal: true,
              descendantsAreFocusable: active,
              descendantsAreTraversable: active,
              child: slot.content!,
            ),
          ),
        ),
      ),
      slot,
    );
    if (!active) (slot.box as ItemRenderBoundary?)?.visible = false;
  }

  void _retire(RecyclerSlot slot) {
    active.remove(slot.index);
    (pool[slot.type] ??= []).add(slot);
  }

  RecyclerSlot _obtain(int index) {
    var slot = active[index];
    if (slot == null) {
      final type = typeOf(index);
      final candidates = pool[type];
      if (candidates == null || candidates.isEmpty) {
        slot = RecyclerSlot(type, index);
        slots.add(slot);
      } else {
        slot = candidates.removeLast();
        if (candidates.isEmpty) pool.remove(type);
      }
      active[index] = slot;
    }
    return slot;
  }

  // 必须在 buildScope 刷新脏子树前丢弃失效绑定，避免越界或旧结构读取新类型的数据。
  void _discardInvalidSpares() {
    final count = childCount;
    pool.removeWhere((type, candidates) {
      candidates.removeWhere((slot) {
        if (slot.index < count && slot.type == typeOf(slot.index)) return false;
        discard(slot);
        return true;
      });
      return candidates.isEmpty;
    });
  }

  @override
  bool beginLayout() {
    if (_prepared == generation) return false;
    _prepared = generation;
    final count = childCount;
    _build(() {
      for (final entry in active.entries.toList(growable: false)) {
        // 先保留到本轮结束，零容量池也可以马上把槽位交给新条目。
        if (entry.key >= count || entry.value.type != typeOf(entry.key)) _retire(entry.value);
      }
      _discardInvalidSpares();
    });
    return false;
  }

  @override
  void prepareWindow(List<int> window, {bool sliding = false}) {
    retireOutside(window, sliding, (slot) {
      (pool[slot.type] ??= []).add(slot);
    });
  }

  @override
  RenderBox layoutChild(int index, BoxConstraints constraints) {
    final slot = _obtain(index);
    final rebound = slot.index != index;
    if (rebound || !slot.active || slot.child == null || slot.generation != generation || _scopeDirty) {
      _build(() => _update(slot, active: true, index: index));
    }
    slot.box!.layout(constraints, parentUsesSize: true);
    return slot.box!;
  }

  @override
  void endLayout(List<int> window, {bool sliding = false}) {
    if (!sliding) prepareWindow(window);
    this.window = window;
    if (pool.isEmpty && !_scopeDirty) return;
    _build(() {
      var spares = pool.values.fold(0, (count, candidates) => count + candidates.length);
      while (spares > _config.maxRecycledItems) {
        final type = pool.keys.first;
        final candidates = pool[type]!;
        discard(candidates.removeAt(0));
        spares--;
        if (candidates.isEmpty) pool.remove(type);
      }
      for (final candidates in pool.values) {
        for (final slot in candidates) {
          _update(slot, active: false);
        }
      }
    });
  }

  @override
  Iterable<RenderBox> get parked sync* {
    for (final candidates in pool.values) {
      for (final slot in candidates) {
        if (slot.box case final box?) yield box;
      }
    }
  }

  @override
  void forgetChild(Element child) {
    final slot = child.slot! as RecyclerSlot;
    final candidates = pool[slot.type];
    if (candidates != null && candidates.remove(slot) && candidates.isEmpty) pool.remove(slot.type);
    super.forgetChild(child);
  }
}
