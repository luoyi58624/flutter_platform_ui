part of 'window.dart';

/// 同一 [WinWindowHost] 下的逻辑工作区，不创建新的路由、宿主或平台窗口。
/// 由 [WinWindowManager] 维护；增删、改名和激活通过管理器通知。
final class WinWorkspace {
  WinWorkspace._(this.manager, this._name);

  final WinWindowManager manager;
  final _hidden = <WinWindow>{};
  final _undo = <WinWindow, (WinWindowMode, _WindowPosition?, Size)>{};
  WinWindowLayout? _lastLayout;
  WinWindow? _active;
  String _name;
  bool _closed = false;

  bool get closed => _closed;
  bool get active => !closed && manager._current == this;

  /// 用户指定的名称。空字符串表示自动按顺序编号，由应用决定本地化格式。
  String get name => _name;
  set name(String value) {
    final next = value.trim();
    if (closed || _name == next) return;
    _name = next;
    manager._changed();
  }

  /// 包含普通、最小化和固定到所有工作区的窗口。不以窗口标题或业务 id 判断归属。
  bool contains(WinWindow window) =>
      window.manager == manager && !window.closed && !closed && (window.workspace == this || window.onEveryWorkspace);

  /// 任务栏次序。
  Iterable<WinWindow> get windows => manager.windows.where(contains);

  /// 从顶到底排列的窗口，含已最小化的窗口。适用于任务视图。
  Iterable<WinWindow> get frontToBack => manager._stack.reversed.where(contains);

  /// 可以撤销的最后一次批量排列。手动移动过的窗口不再参与撤销。
  WinWindowLayout? get lastLayout => _undo.isEmpty ? null : _lastLayout;

  /// 只排列当前桌面的可见可缩放窗口。不能满足最小尺寸时可提前禁用菜单命令。
  bool canArrange(WinWindowLayout layout, Size area) => layout._plan(this, area) != null;

  /// 以工作区左上角为原点一次性排列窗口。不会改变前后台顺序、焦点或其他窗口的最小化状态。
  /// 没有合适的窗口或无法放下时返回 false，不修改已有的撤销记录。
  bool arrange(WinWindowLayout layout, Size area) {
    final plan = layout._plan(this, area);
    if (plan == null) return false;
    _undo.clear();
    _lastLayout = layout;
    for (final MapEntry(key: w, value: rect) in plan.entries) {
      w._forgetPlacement();
      _undo[w] = (w.mode, w._position, w._size);
      w._mode = .normal;
      w._position = (origin: rect.topLeft, draggedIn: null);
      w._size = rect.size;
    }
    manager._changed();
    return true;
  }

  /// 还原最近一批窗口原有的贴靠方式及普通位置。已关闭、移走或手动调整的窗口不会被覆盖。
  bool undoArrangement() {
    if (!active || _undo.isEmpty) return false;
    _undo.forEach((w, placement) {
      final (mode, position, size) = placement;
      w._mode = mode;
      w._position = position;
      w._size = size;
    });
    _undo.clear();
    manager._changed();
    return true;
  }

  void _focusNext() {
    _active = frontToBack.where((w) => !w.minimized).firstOrNull;
  }

  /// 其他工作区移动过来的窗口不能盖住本工作区的同层焦点窗口。
  void _raiseActive() {
    if (_active case final window?) manager._raise(window);
  }

  /// 切换到此工作区并恢复上一次的活动窗口。切换本身不还原已经最小化的窗口。
  void activate() {
    if (closed || active) return;
    manager._current = this;
    if (_active == null) _focusNext();
    _raiseActive();
    manager._changed();
  }

  /// 移除工作区而不是关闭应用。窗口进入左邻（首项用右邻），不会触发关闭确认。
  /// 不能移除最后一个工作区；已经失效的句柄不会影响后来创建的工作区。
  bool close() {
    final order = manager._workspaces;
    final index = order.indexOf(this);
    if (index < 0 || order.length < 2) return false;
    final destination = order[index == 0 ? 1 : index - 1];
    for (final window in manager.windows) {
      if (window._workspace == this) window._workspace = destination;
    }
    if (active) {
      manager._current = destination;
      destination._active = _active ?? destination._active;
      if (destination._active == null) destination._focusNext();
    }
    if (destination.active) destination._raiseActive();
    if (destination._active == null) destination._hidden.addAll(_hidden);
    _closed = true;
    _active = null;
    _undo.clear();
    _hidden.clear();
    order.removeAt(index);
    manager._changed();
    return true;
  }
}
