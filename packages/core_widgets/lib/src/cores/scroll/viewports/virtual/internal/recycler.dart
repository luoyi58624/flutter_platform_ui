part of 'items.dart';

/// 回收时保留 Element、State 和 RenderObject。新序号先通知业务，再测量内容。
class const RecyclerItems(super.items, {super.key, super.paddingListenable}) extends LazyItems {
  @override
  RecyclerElement createElement() => .new(this);
}

class IndexBinding(var int _value) extends ChangeNotifier implements ValueListenable<int> {
  @override
  int get value => _value;

  void bind(int value, {bool refresh = false}) {
    if (_value == value && !refresh) return;
    _value = value;
    notifyListeners();
  }
}

class RecyclerSlot(super.type, super.index) extends Slot {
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

class RecyclerElement(RecyclerItems super.widget) extends SlotRegistry<RecyclerSlot> {
  final Map<Object?, List<RecyclerSlot>> pool = {};
  // 独立作用域保证子树只在布局中、绑定到有效序号之后刷新，不会以过期序号重建。
  late final BuildScope _scope = .new(scheduleRebuild: _markScopeDirty);

  @override
  BuildScope get buildScope => _scope;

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

  @override
  RecyclerSlot _obtain(int index) {
    final type = typeOf(index);
    final candidates = pool[type];
    if (candidates == null) {
      final slot = RecyclerSlot(type, index);
      slots.add(slot);
      return slot;
    }
    final slot = candidates.removeLast();
    if (candidates.isEmpty) pool.remove(type);
    return slot;
  }

  // 必须在 buildScope 刷新脏子树前丢弃失效绑定，避免越界或旧结构读取新类型的数据。
  @override
  bool _prepare(int count) {
    bool invalid(RecyclerSlot slot) {
      if (slot.index < count && slot.type == typeOf(slot.index)) return false;
      discard(slot);
      return true;
    }

    _build(() {
      active.removeWhere((_, slot) => invalid(slot));
      pool.removeWhere((_, candidates) => (candidates..removeWhere(invalid)).isEmpty);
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
  void _bind(RecyclerSlot slot, int index) => _build(() => _update(slot, active: true, index: index));

  @override
  void endLayout(List<int> window, {bool sliding = false}) {
    if (!sliding) prepareWindow(window);
    this.window = window;
    if (pool.isEmpty && !_scopeDirty) return;
    _build(() {
      while (slots.length - active.length > _config.maxRecycledItems) {
        final type = pool.keys.first;
        final candidates = pool[type]!;
        discard(candidates.removeAt(0));
        if (candidates.isEmpty) pool.remove(type);
      }
      for (final candidates in pool.values) {
        for (final slot in candidates) {
          _update(slot, active: false);
        }
      }
    });
    for (final candidates in pool.values) {
      for (final slot in candidates) {
        slot.park();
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
