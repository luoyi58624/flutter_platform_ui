part of '../engin.dart';

extension _OwnershipEvents on EventEngin {
  /// 升级时所有触点要么一起交给缩放，要么全部保持原状。
  bool _commitOwnedScale() {
    final group = _scaleState!;
    _Route? owned;
    for (final route in _Route.active) {
      if (route._owner == null || !_belongs(route) || route._ended) continue;
      if (!route._allowsRaw(this) && (!route._upgrade || !route._inScale(this))) return false;
      if (route._inScale(this)) owned = route;
    }
    return owned == null || owned._claim(this, group, true, false);
  }
}

extension _RouteOwnership on _Route {
  bool _allowsRaw(EventEngin host) => _owner == null || identical(_owner, host);

  /// 失权者只保留明确获准的缩放能力，不再接收原始指针。
  void _reserveScale(EventEngin host) {
    if (_upgrade && host._shape.scale && host._canTransform(down)) {
      _admitScale(host);
    }
  }

  bool _hasAncestor(EventEngin owner, Axis? axis) {
    if (_closed || !_allowsRaw(owner) || !owner._live) return false;
    final index = hosts.indexOf(owner);
    final drags = _drags;
    if (index < 0 || drags == null) return false;
    for (var i = index + 1; i < hosts.length; i++) {
      final host = hosts[i];
      if (!host._live || !_allowsRaw(host) || host.scaling) continue;
      if (axis == null ? !host._shape.drag : !host._shape.acceptsDrag(axis)) continue;
      if (drags.engages(host)) return true;
    }
    return false;
  }

  /// 先验证全组，再切换归属，最后发出取消。业务回调始终看到一致的赢家。
  bool _claim(EventEngin host, _ScaleState? group, bool cancelSelfTap, bool upgrade) {
    if (_closed || !host._live || !host._belongs(this)) return false;
    final routes = <_Route>[];
    if (group == null) {
      if (!_allowsRaw(host)) return false;
      routes.add(this);
    } else {
      if (!identical(host._scaleState, group) || group.points.isEmpty) return false;
      for (final id in group.points.keys) {
        final route = _Route.byPointer(id);
        if (route == null || route._closed || route._ended || !host._belongs(route)) return false;
        final old = route._owner;
        if (old != null && old != host) {
          if (!route._upgrade || !route._inScale(host) || !old._live || !old._belongs(route)) return false;
        }
        routes.add(route);
      }
    }
    final pending = <(_Route, EventEngin)>[];
    for (final route in routes) {
      final old = route._owner;
      route._owner = host;
      route._upgrade = upgrade;
      // 首次认领淘汰同链成员；升级只淘汰原持有者，无需额外保存退场名单。
      for (final other in old == null ? route.hosts : [old]) {
        if (other == host) continue;
        route._reserveScale(other);
        pending.add((route, other));
      }
      if (cancelSelfTap) pending.add((route, host));
    }
    for (final (route, target) in pending) {
      if (target == host) {
        route._taps?.cancel(host);
      } else if (target._belongs(route)) {
        route.drop(target, cancelRaw: true);
      }
    }
    return host._live &&
        (group == null || identical(host._scaleState, group)) &&
        routes.every((r) => !r._closed && host._belongs(r) && r._allowsRaw(host));
  }

  void _tryOwnedScaleUpgrades() {
    final scales = _scales;
    if (scales == null || _Route.count < 2) return;
    for (final host in scales.toList()) {
      final points = host._scaleState?.points;
      if (!host._live || host.scaling || points == null || points.length < 2) continue;
      for (final id in points.keys) {
        final route = _Route.byPointer(id);
        if (route != null && route._upgrade && !route._allowsRaw(host)) {
          host._startScale(last);
          break;
        }
      }
    }
  }
}
