part of '../engin.dart';

/// 先投递按指针订阅，再投递全局观察。只在增删时复制，旧快照也会立即跳过已注销的回调。
final class _Observation {
  _Observation(this.callback, this.viewId, this.pointer) {
    final index = pointer == null ? -1 : active.indexWhere((o) => o.pointer == null);
    active = [...active]..insert(index < 0 ? active.length : index, this);
    // 未接管的视图仍由应用原有入口通知；空白区可能不命中任何引擎宿主。
    if (viewId == null || !EventEngin.ownsView(viewId!)) {
      _bridge = GestureBinding.instance.pointerRouter;
      if (pointer == null) {
        _bridge!.addGlobalRoute(_forward);
      } else {
        _bridge!.addRoute(pointer!, _forward);
      }
    }
  }

  static List<_Observation> active = const [];
  final int? viewId, pointer;
  PointerRoute? callback;
  PointerRouter? _bridge;

  bool _matches(PointerEvent e) => (viewId == null || viewId == e.viewId) && (pointer == null || pointer == e.pointer);

  void _forward(PointerEvent e) {
    if (_matches(e) && !EventEngin.ownsView(e.viewId)) callback?.call(e);
  }

  void dispose() {
    if (callback == null) return;
    callback = null;
    active = [...active]..remove(this);
    if (pointer == null) {
      _bridge?.removeGlobalRoute(_forward);
    } else {
      _bridge?.removeRoute(pointer!, _forward);
    }
  }

  /// 只给未被命中路径处理的信号提供一次滚动回退；平台应答仍由 binding 统一发送。
  static bool notify(List<_Observation> observers, PointerEvent event, bool consumed) {
    final outer = EventEngin._active;
    PointerEventDetails? signal;
    if (!consumed && event is PointerSignalEvent) {
      signal = PointerEventDetails(
        originalEvent: event,
        globalPosition: event.position,
        localPosition: event.localPosition,
        delta: event is PointerScrollEvent ? event.scrollDelta : Offset.zero,
      );
    }
    EventEngin._active = signal;
    try {
      for (final entry in observers) {
        if (!entry._matches(event)) continue;
        try {
          entry.callback?.call(event);
        } catch (error, stack) {
          EventEngin._report(error, stack);
        }
        if (signal != null && (signal.defaultPrevented || signal.remainingDelta != signal.delta)) {
          consumed = true;
          EventEngin._active = null;
        }
      }
      return consumed;
    } finally {
      signal?._expire();
      EventEngin._active = outer;
    }
  }
}
