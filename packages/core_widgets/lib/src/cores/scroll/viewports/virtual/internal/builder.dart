part of 'items.dart';

class const BuilderItems(super.items, {super.key}) extends LazyItems {
  @override
  BuilderElement createElement() => .new(this);
}

/// 只有真正申请离屏保活的条目才建立句柄表。普通条目不需要额外的状态树。
class const _KeptBoundary({super.key, required super.repaintBoundary, super.index, required super.child})
    extends ItemBoundary {
  @override
  _KeptElement createElement() => .new(this);
}

class _KeptElement(_KeptBoundary super.widget) extends SingleChildRenderObjectElement with NotifiableElementMixin {
  Map<Listenable, VoidCallback>? _handles;

  bool get kept => _handles?.isNotEmpty ?? false;

  @override
  bool onNotification(Notification notification) {
    if (notification is KeepAliveNotification) {
      final handle = notification.handle;
      final handles = _handles ??= {};
      void release() {
        final callback = handles.remove(handle);
        if (callback != null) handle.removeListener(callback);
        // 活跃条目等离开窗口时再检查，停放中的条目需要唤醒父视口以便卸载。
        if (handles.isEmpty && mounted && slot is Slot && !(slot! as Slot).active) {
          renderObject.parent?.markNeedsLayout();
        }
      }

      if (!handles.containsKey(handle)) {
        handles[handle] = release;
        handle.addListener(release);
      }
    }
    return false;
  }

  @override
  void unmount() {
    _handles?.forEach((handle, callback) => handle.removeListener(callback));
    super.unmount();
  }
}

// 子树属于外层 BuildScope：条目自身的 setState 走正常 build 阶段，只有创建与配置刷新发生在布局中。
class BuilderElement(BuilderItems super.widget) extends SlotRegistry<Slot> {
  // 离开窗口但请求了 KeepAlive 的槽位。
  final Map<int, Slot> kept = {};

  bool _keepsAlive(Slot slot) =>
      slot.child is _KeptElement && (slot.child! as _KeptElement).kept ||
      (slot.box!.parentData! as VirtualItemParentData).keepAlive;

  void _refresh(Slot slot) {
    slot.generation = generation;
    final config = _config;
    final separator = config._separator;
    final index = separator == null ? slot.index : slot.index ~/ 2;
    final split = separator != null && slot.index.isOdd;
    final child = split ? separator(this, index) : config._builder!(this, index);
    final semantics = config.addSemanticIndexes && !split ? index : null;
    final key = child.key == null ? null : ValueKey(child.key);
    final repaint = config.addRepaintBoundaries;
    final wrapped = config.addAutomaticKeepAlives
        ? _KeptBoundary(key: key, repaintBoundary: repaint, index: semantics, child: child)
        : !repaint && semantics == null
        ? child
        : ItemBoundary(key: key, repaintBoundary: repaint, index: semantics, child: child);
    slot.child = updateChild(slot.child, wrapped, slot);
  }

  /// 槽位复用和宽度迁移必须使用同一份业务 Key，不能拿边界包装层的 Key 反查。
  Key? _itemKey(Slot slot) {
    if (_config.findChildIndexCallback == null || _config._separator != null && slot.index.isOdd) return null;
    final root = slot.child?.widget;
    return root is ItemBoundary ? root.child?.key : root?.key;
  }

  @override
  Key? keyAt(int index) => _itemKey(active[index]!);

  @override
  int? slotForKey(Key key) {
    final index = _config.findChildIndexCallback?.call(key);
    return index == null || index < 0 || index >= businessCount ? null : index * rowStride;
  }

  @override
  bool _prepare(int count) {
    var moved = false;
    owner!.buildScope(this, () {
      final placed = <int, Slot>{};
      final stayed = <Slot>[];
      // 按 Key 找到新序号的槽位优先占位；原地不动的槽位与它冲突时销毁，不留下脱离登记的子树。
      for (final slot in slots.toList(growable: false)) {
        final key = _itemKey(slot);
        final index = key == null ? slot.index : slotForKey(key);
        // 显式增删本身也会移动 Key。只在实际去向偏离通知时，才判为额外的业务重排。
        if (!moved && key != null && index != renderObject.shiftedIndex(slot.index)) moved = true;
        if (index == null || index >= count) {
          discard(slot);
        } else if (index == slot.index) {
          stayed.add(slot);
        } else if (placed.containsKey(index)) {
          discard(slot);
        } else {
          slot.index = index;
          placed[index] = slot;
        }
      }
      for (final slot in stayed) {
        if (placed.containsKey(slot.index)) {
          discard(slot);
        } else {
          placed[slot.index] = slot;
        }
      }
      active.clear();
      kept.clear();
      for (final slot in placed.values) {
        (slot.active ? active : kept)[slot.index] = slot;
        _refresh(slot);
      }
    });
    return moved;
  }

  @override
  Slot _obtain(int index) => kept.remove(index) ?? .new(null, index);

  @override
  void _bind(Slot slot, int index) {
    if (slot.child == null) slots.add(slot);
    if (slot.child == null || slot.generation != generation) {
      owner!.buildScope(this, () => _refresh(slot));
    }
    slot.active = true;
  }

  // 回收即销毁，窗口确定前不回收：边界条目不会在同一轮先销毁再重建而丢失 State。
  @override
  void endLayout(List<int> window, {bool sliding = false}) {
    List<Slot>? dropped;
    // 无论句柄释放还是 KeepAlive 父数据变更，都会单独请求布局，不走平移快路。
    if (!sliding && kept.isNotEmpty) {
      kept.removeWhere((_, slot) {
        if (_keepsAlive(slot)) return false;
        (dropped ??= []).add(slot);
        return true;
      });
    }
    retireOutside(window, sliding, (slot) {
      slot.active = false;
      if (_keepsAlive(slot)) {
        renderObject.unbindSelectionItem(slot.box!);
        kept[slot.index] = slot..park();
      } else {
        (dropped ??= []).add(slot);
      }
    });
    if (dropped case final retiring?) owner!.buildScope(this, () => retiring.forEach(discard));
    this.window = window;
  }

  @override
  void forgetChild(Element child) {
    final slot = child.slot! as Slot;
    if (identical(kept[slot.index], slot)) kept.remove(slot.index);
    super.forgetChild(child);
  }
}
