part of 'dispatcher.dart';

/// 显式认领才需要的成员资格，旧赢家离场后仍保留失权记录直到物理终态。
final class _PointerOwnership {
  EventDispatcher? owner;
  EventDispatcher? pendingOwner;
  bool cancelSelfTap = false;
  bool allowScaleUpgrade = false;
  final retired = <EventDispatcher>{};
  final scaleAllowed = <EventDispatcher>{};
  // 未收到按下或已收到取消的成员，不能再补发原始取消。
  final rawInactive = <EventDispatcher>{};
}

extension _OwnershipEvents on EventDispatcher {
  void _bindOwnership(ElGestureDetails details, _ScaleState? scale) {
    final input = details.pointerEvent;
    if (input == null || input is PointerHoverEvent || input is PointerSignalEvent) return;
    final route = EventDispatcher._routes[input.pointer];
    if (route == null || !route.hosts.contains(this)) return;
    GestureDetailsAccess.installEagerResolver(_EagerGesture.resolve);
    DragDetailsAccess.installAncestorDragResolver(_EagerGesture.resolveAncestorDragConsumer);
    details.bindEagerSource(scale ?? this, route.down);
  }

  bool _canStartOwnedScale() {
    final points = _scaleState?.points;
    if (points == null || points.isEmpty) return false;
    if (EventDispatcher._routes.values.any(
      (route) =>
          !route._closed &&
          !route._ended &&
          (route._ownership?.retired.contains(this) ?? false) &&
          !(route._ownership?.scaleAllowed.contains(this) ?? false),
    )) {
      return false;
    }
    final routes = points.keys.map((pointer) => EventDispatcher._routes[pointer]).toList();
    if (!routes.any((route) => route?._ownership != null)) return true;
    return routes.every((route) => route != null && route._canTakeScale(this));
  }

  bool _commitOwnedScale() {
    final state = _scaleState;
    if (state == null || state.points.isEmpty) return false;
    final routes = state.points.keys.map((pointer) => EventDispatcher._routes[pointer]).toList();
    if (!routes.any((route) => route?._ownership != null)) return true;
    if (!routes.every((route) => route != null && route._canTakeScale(this))) return false;
    final notifications = <VoidCallback>[];
    for (final route in routes) {
      route!._commitOwnership(this, cancelSelfTap: true, allowScaleUpgrade: false, notifications: notifications);
    }
    for (final notify in notifications) {
      notify();
    }
    return _live && identical(_scaleState, state) && state.points.isNotEmpty;
  }
}

/// 事件详情上的认领入口：判断祖先拖拽消费者并执行显式手势认领。
abstract final class _EagerGesture {
  static bool resolveAncestorDragConsumer(ElDragEventDetails details) {
    final source = details.eagerOwner;
    final owner = source is _ScaleState ? source.host : source;
    final down = details.eagerDown;
    if (owner is! EventDispatcher || down == null || !owner._live) return false;
    final route = EventDispatcher._routes[down.pointer];
    if (route == null || !identical(route.down, down) || route._closed || route._rejected || !route._allowsRaw(owner)) {
      return false;
    }
    final index = route.hosts.indexOf(owner);
    final drags = route._drags;
    if (index < 0 || drags == null) return false;
    final axis = details.dragAxis;
    for (var i = index + 1; i < route.hosts.length; i++) {
      final host = route.hosts[i];
      if (!host._live || !route._allowsRaw(host) || host._scaling) continue;
      if (axis == null ? !host._shape.drag : !host._shape.acceptsDrag(axis)) continue;
      if (drags.engages(host) || drags.deferredStarts?.containsKey(host) == true) return true;
    }
    return false;
  }

  static void resolve(ElGestureDetails details, bool cancelSelfTap, bool allowScaleUpgrade) {
    final source = details.eagerOwner;
    final owner = source is _ScaleState ? source.host : source;
    final down = details.eagerDown;
    if (owner is! EventDispatcher || down == null || !owner._live) return;
    final route = EventDispatcher._routes[down.pointer];
    if (route == null || !identical(route.down, down) || route._closed || route._rejected) return;
    // 缩放认领整组触点，普通回调只认领自己的指针。
    if (source is _ScaleState && identical(source, owner._scaleState) && source.points.length >= 2) {
      final points = source.points;
      final routes = points.keys.map((pointer) => EventDispatcher._routes[pointer]).toList();
      if (!routes.every((route) => route != null && route._canTakeScale(owner))) return;
      final notifications = <VoidCallback>[];
      for (final route in routes) {
        route!._commitOwnership(
          owner,
          cancelSelfTap: cancelSelfTap,
          allowScaleUpgrade: allowScaleUpgrade,
          notifications: notifications,
        );
      }
      for (final notify in notifications) {
        notify();
      }
      return;
    }
    route._requestOwnership(owner, cancelSelfTap: cancelSelfTap, allowScaleUpgrade: allowScaleUpgrade);
  }
}

extension _RouteOwnership on _Route {
  bool _allowsRaw(EventDispatcher host) {
    final state = _ownership;
    return state == null ||
        !state.retired.contains(host) && (state.pendingOwner == null || identical(state.pendingOwner, host));
  }

  bool interceptRaw(EventDispatcher host, PointerEvent input) {
    if (!_allowsRaw(host)) {
      final state = _ownership!;
      if (input is PointerDownEvent || input is PointerPanZoomStartEvent) state.rawInactive.add(host);
      // 未决认领失败时恢复真实命中输入；已经失权的成员不再排队。
      if (state.pendingOwner != null && !state.retired.contains(host)) (_pendingRaw ??= []).add((host, input));
      return true;
    }
    if (input is! PointerMoveEvent && input is! PointerPanZoomUpdateEvent) return false;
    // 没有拖拽或缩放参与者的路线不需要为内层手势暂缓外层移动。
    final drags = _drags;
    if (drags == null && _scales == null) return false;
    final index = hosts.indexOf(host);
    final innerGesture =
        index > 0 &&
        hosts.take(index).any((inner) => _allowsRaw(inner) && ((drags?.engages(inner) ?? false) || _inScale(inner)));
    if (!innerGesture) return false;
    (_pendingRaw ??= []).add((host, input));
    return true;
  }

  void _flushRawFor(EventDispatcher host, PointerEvent event) {
    final pending = _pendingRaw;
    if (pending == null) return;
    final original = event.original ?? event;
    final index = pending.indexWhere(
      (entry) => identical(entry.$1, host) && identical(entry.$2.original ?? entry.$2, original),
    );
    if (index < 0) return;
    final entry = pending.removeAt(index);
    if (host._live && hosts.contains(host) && _allowsRaw(host)) host._dispatchRaw(entry.$2);
    if (pending.isEmpty && identical(_pendingRaw, pending)) _pendingRaw = null;
  }

  void _abandonPendingOwnership() {
    final state = _ownership;
    if (state?.pendingOwner == null) return;
    state!.pendingOwner = null;
    if (state.owner == null) _ownership = null;
    final pending = _pendingRaw;
    _pendingRaw = null;
    if (pending == null) return;
    for (final (host, input) in pending) {
      if (host._live && hosts.contains(host) && !interceptRaw(host, input)) host._dispatchRaw(input);
    }
  }

  bool _canTakeScale(EventDispatcher host) {
    if (_closed || _rejected || _ended || !_accepted || !hosts.contains(host) || !host._live) return false;
    final state = _ownership;
    if (state == null) return true;
    if (state.owner != null && (!state.owner!._live || !hosts.contains(state.owner))) return false;
    return identical(state.owner, host) ||
        state.owner == null && (state.pendingOwner == null || identical(state.pendingOwner, host)) ||
        state.scaleAllowed.contains(host);
  }

  void _requestOwnership(EventDispatcher owner, {required bool cancelSelfTap, required bool allowScaleUpgrade}) {
    if (!hosts.contains(owner) || !_allowsRaw(owner) || _closed || _rejected || !owner._live) return;
    final state = _ownership ??= _PointerOwnership();
    if (state.owner != null && !state.owner!._live) return;
    if (_accepted) {
      final notifications = <VoidCallback>[];
      _commitOwnership(
        owner,
        cancelSelfTap: cancelSelfTap,
        allowScaleUpgrade: allowScaleUpgrade,
        notifications: notifications,
      );
      for (final notify in notifications) {
        notify();
      }
      return;
    }
    state.pendingOwner = owner;
    state.cancelSelfTap = state.cancelSelfTap || cancelSelfTap;
    state.allowScaleUpgrade = allowScaleUpgrade;
    if (!_begun) _entry ??= GestureBinding.instance.gestureArena.add(pointer, this);
    claim();
  }

  void _commitPendingOwnership() {
    final state = _ownership;
    final owner = state?.pendingOwner;
    if (state == null || owner == null) return;
    if (!owner._live || !hosts.contains(owner)) {
      _abandonPendingOwnership();
      return;
    }
    final notifications = <VoidCallback>[];
    _commitOwnership(
      owner,
      cancelSelfTap: state.cancelSelfTap,
      allowScaleUpgrade: state.allowScaleUpgrade,
      notifications: notifications,
    );
    for (final notify in notifications) {
      notify();
    }
  }

  void _commitOwnership(
    EventDispatcher owner, {
    required bool cancelSelfTap,
    required bool allowScaleUpgrade,
    required List<VoidCallback> notifications,
  }) {
    final state = _ownership ??= _PointerOwnership();
    state.owner = owner;
    state.pendingOwner = null;
    state.retired.remove(owner);
    state.scaleAllowed.remove(owner);
    final losers = hosts.where((host) => host != owner && !state.retired.contains(host)).toList();
    // 多指认领先提交全部资格，再调用任意业务取消，避免取消回调观察到半提交状态。
    for (final host in losers) {
      state.retired.add(host);
      if (allowScaleUpgrade && host._shape.scale && host._canTransform(down)) {
        state.scaleAllowed.add(host);
        (_scales ??= _RouteScales(this)).admit(host);
      }
    }
    _pendingRaw?.removeWhere((entry) => state.retired.contains(entry.$1));
    if (_pendingRaw?.isEmpty == true) _pendingRaw = null;
    if (losers.isNotEmpty) {
      notifications.add(() {
        for (final host in losers) {
          if (hosts.contains(host)) drop(host, cancelRaw: true);
        }
      });
    }
    if (cancelSelfTap) notifications.add(() => _taps?.cancel(owner));
  }

  void _tryOwnedScaleUpgrades() {
    final scales = _scales;
    if (scales == null) return;
    for (final host in scales.members.toList()) {
      final points = host._scaleState?.points;
      if (!host._live || host._scaling || points == null || points.length < 2) continue;
      final upgrading = points.keys.any(
        (pointer) => EventDispatcher._routes[pointer]?._ownership?.scaleAllowed.contains(host) ?? false,
      );
      if (upgrading && host._canStartOwnedScale()) host._startScale(last);
    }
  }
}
