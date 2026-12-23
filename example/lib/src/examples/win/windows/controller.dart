part of 'index.dart';

enum WinPlacement { floating, maximized, left, right, topLeft, topRight, bottomLeft, bottomRight }

/// 一个 id 对应一个常驻的应用子树。激活和最小化不更换 child。
class WinWindow {
  WinWindow._(this._owner, this.id, this.title, this.icon, this.child, this.initialSize, this._cascade);

  final WinWindowController _owner;
  final Object id;
  final String title;
  final Widget icon;
  final Widget child;
  final Size initialSize;
  final int _cascade;

  bool _minimized = false;
  bool get minimized => _minimized;
  WinPlacement _placement = WinPlacement.floating;
  WinPlacement get placement => _placement;
  bool get maximized => placement == WinPlacement.maximized;
  Rect? _normal;
  Rect _bounds = Rect.zero;
  Rect get bounds => _bounds;

  void activate() => _owner._activate(this);
  void minimize() => _owner._minimize(this);
  void close() => _owner._close(this);
  void toggleMaximize() => place(maximized ? .floating : .maximized);

  void place(WinPlacement target) {
    if (_owner[id] != this) return;
    _placement = target;
    _owner._activate(this, force: true);
  }

  /// 连续移动和缩放只更新当前窗口的几何，不通知桌面或任务栏。
  void setBounds(Rect rect) {
    if (_owner[id] != this || !rect.isFinite || rect.isEmpty) return;
    _normal = rect;
    if (placement != .floating) {
      place(.floating);
    } else {
      _owner._render?.updateBounds(this);
    }
  }

  Rect _resolve(Size area) {
    final offset = Offset(_cascade * 24, _cascade * 24);
    _normal ??= Rect.fromCenter(
      center: area.center(Offset.zero) + offset,
      width: initialSize.width,
      height: initialSize.height,
    );
    return placement == .floating ? _fit(_normal!, area) : _snapBounds(placement, area);
  }
}

/// 任务栏使用注册顺序，工作区单独维护从后向前的层序。
class WinWindowController extends ChangeNotifier {
  final _entries = <Object, WinWindow>{};
  final _order = <WinWindow>[];
  final _desktop = <WinWindow>{};
  _RenderWindows? _render;

  Iterable<WinWindow> get windows => _entries.values;
  WinWindow? operator [](Object id) => _entries[id];
  WinWindow? get active => _order.reversed.where((w) => !w.minimized).firstOrNull;

  WinWindow open({
    required Object id,
    required String title,
    required Widget icon,
    required Widget child,
    Size size = const Size(540, 350),
  }) {
    final existing = this[id];
    if (existing != null) {
      existing.activate();
      return existing;
    }
    final window = WinWindow._(this, id, title, icon, child, size, _entries.length % 6);
    _entries[id] = window;
    _order.add(window);
    _desktop.clear();
    notifyListeners();
    return window;
  }

  void _activate(WinWindow window, {bool force = false}) {
    if (this[window.id] != window || (!force && active == window)) return;
    _desktop.clear();
    window._minimized = false;
    _order
      ..remove(window)
      ..add(window);
    notifyListeners();
  }

  void _minimize(WinWindow window) {
    if (this[window.id] != window || window.minimized) return;
    window._minimized = true;
    notifyListeners();
  }

  void _close(WinWindow window) {
    if (this[window.id] != window) return;
    _desktop.remove(window);
    _entries.remove(window.id);
    _order.remove(window);
    notifyListeners();
  }

  /// 只还原本次“显示桌面”收起的窗口，保留原有层序。
  void toggleDesktop() {
    if (_desktop.isEmpty) {
      _desktop.addAll(_order.where((w) => !w.minimized));
      for (final w in _desktop) {
        w._minimized = true;
      }
    } else {
      for (final w in _desktop) {
        w._minimized = false;
      }
      _desktop.clear();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _order.clear();
    _entries.clear();
    _desktop.clear();
    super.dispose();
  }
}

const _minSize = Size(220, 120);

Rect _fit(Rect rect, Size area) {
  final width = math.min(area.width, math.max(_minSize.width, rect.width));
  final height = math.min(area.height, math.max(_minSize.height, rect.height));
  return Rect.fromLTWH(
    rect.left.clamp(0.0, area.width - width),
    rect.top.clamp(0.0, area.height - height),
    width,
    height,
  );
}

Rect _snapBounds(WinPlacement placement, Size area) {
  final w = area.width / 2;
  final h = area.height / 2;
  final rect = switch (placement) {
    .left => Rect.fromLTWH(0, 0, w, area.height),
    .right => Rect.fromLTWH(w, 0, w, area.height),
    .topLeft => Rect.fromLTWH(0, 0, w, h),
    .topRight => Rect.fromLTWH(w, 0, w, h),
    .bottomLeft => Rect.fromLTWH(0, h, w, h),
    .bottomRight => Rect.fromLTWH(w, h, w, h),
    .maximized => Offset.zero & area,
    .floating => throw StateError('浮动窗口使用自己的位置'),
  };
  // 吸附后工作区仍可能缩小，保留标题栏可操作的最小尺寸。
  return _fit(rect, area);
}
