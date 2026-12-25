part of 'focus.dart';

/// 原生 Focus 控件的键盘焦点指示。仅观察 [node]，不会改变其挂接或释放节点。
///
/// 在节点换绑或宿主卸载时调用 [dispose]。Div 的子组件直接读取
/// `Div.of(context).hasFocusVisible`，不需要重复监听。
final class FocusVisibility extends ChangeNotifier implements ValueListenable<bool> {
  /// 监听主焦点的变化。已经持焦的节点没有可追溯的历史来源，默认不亮环。
  FocusVisibility(this.node) : _primary = node.hasPrimaryFocus {
    node.addListener(_sync);
  }

  /// 由宿主持有的焦点节点。
  final FocusNode node;
  bool _primary;
  FocusRing? _ring;

  /// 仅在本次主焦点来自键盘导航、且尚未被指针收环时为真。
  @override
  bool get value => _ring != null;

  void _sync() {
    if (_primary == node.hasPrimaryFocus) return;
    _primary = node.hasPrimaryFocus;
    if (!_primary) {
      _retract();
      return;
    }
    final context = node.context;
    if (context == null || !context.mounted) return;
    final reason = FocusOrigin.reasonFor(node) ?? FocusOrigin.inferred;
    if (reason == FocusReason.keyboard) {
      _ring = FocusRing(context, _retract);
      notifyListeners();
    }
  }

  void _retract() {
    if (_ring == null) return;
    _ring!.dispose();
    _ring = null;
    notifyListeners();
  }

  @override
  void dispose() {
    node.removeListener(_sync);
    _ring?.dispose();
    _ring = null;
    super.dispose();
  }
}

/// 焦点环的全局登记：按视图分桶记录亮环节点，指针按下或切到触摸模式时统一收环。
@internal
final class FocusRing {
  /// 只有亮环节点才持有登记，收环和卸载时必须释放。
  FocusRing(BuildContext context, this._retractOwner) {
    updateView(context);
  }

  final VoidCallback _retractOwner;
  int? _bucket;

  // 仅在断言中递增，便于验证无焦点节点的常态开销。
  static int debugListenerAdds = 0;
  static int debugListenerRemoves = 0;
  static int debugViewLookups = 0;

  /// 跨 View 重挂时先登记新桶，避免最后一个环搬迁时重新安装全局监听。
  void updateView(BuildContext context) {
    assert(() {
      debugViewLookups++;
      return true;
    }());
    final previous = _bucket;
    final bucket = View.maybeOf(context)?.viewId ?? _globalViewId;
    if (previous == bucket) return;
    _bucket = bucket;
    _register(_retractOwner, viewId: bucket);
    if (previous != null) _unregister(_retractOwner, viewId: previous);
  }

  /// 从当前 View 的指针路由中撤销登记。
  void dispose() {
    final bucket = _bucket;
    if (bucket == null) return;
    _bucket = null;
    _unregister(_retractOwner, viewId: bucket);
  }

  /// 取不到 [View.viewId] 时的兜底桶：登记在这里的视图，任何 View 的指针按下都收环。
  ///
  /// 单个 [FlutterView] 的 viewId 恒为 0，与浏览器「一个 document 一个
  /// `:focus-visible`」同构；多 View（多窗口/多 embedding）各自收自己的环。
  static const int _globalViewId = -1;

  /// 正在显示焦点环的视图，按 [View.viewId] 分桶。
  ///
  /// 指针按下（同一 View 内任意位置）都要让它们立刻收环：焦点环属于「上一次键盘
  /// 导航」的产物，指针一落地就过期。用「无 View（单个 View 时就是全局）」一条
  /// 全局路由 + 按 viewId 分桶，而不是每个 Div 各挂一个 handler，避免监听泄漏
  /// 和 O(n) 重复分发。
  static final Map<int, Set<VoidCallback>> _owners = <int, Set<VoidCallback>>{};
  static int _ownerCount = 0;
  static FocusManager? _focusManager;

  /// 视图点亮焦点环时登记；同一回调重复登记无副作用（幂等）。
  static void _register(VoidCallback retract, {required int viewId}) {
    final owners = _owners.putIfAbsent(viewId, () => <VoidCallback>{});
    if (!owners.add(retract)) return;
    if (_ownerCount++ == 0) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_handleGlobalPointer);
      _focusManager = FocusManager.instance..addHighlightModeListener(_handleHighlightModeChanged);
      assert(() {
        debugListenerAdds++;
        return true;
      }());
    }
  }

  /// 视图收环/卸载时注销；最后一个持有者离开即移除全局路由。
  static void _unregister(VoidCallback retract, {required int viewId}) {
    final owners = _owners[viewId];
    if (owners == null || !owners.remove(retract)) return;
    if (owners.isEmpty) _owners.remove(viewId);
    if (--_ownerCount <= 0) {
      _ownerCount = 0;
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleGlobalPointer);
      _focusManager!.removeHighlightModeListener(_handleHighlightModeChanged);
      _focusManager = null;
      assert(() {
        debugListenerRemoves++;
        return true;
      }());
    }
  }

  static void _handleHighlightModeChanged(FocusHighlightMode mode) {
    if (mode != FocusHighlightMode.touch) return;
    // 高亮模式是全局状态，收环时回调会注销自己，先取所有桶的快照。
    final retractors = [for (final owners in _owners.values) ...owners];
    for (final retract in retractors) {
      retract();
    }
  }

  // 多 FlutterView 各自收自己的环；单 View 场景下 viewId 恒为 0，等价于全局。
  static void _handleGlobalPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _retract(event.viewId);
    if (event.viewId != _globalViewId) _retract(_globalViewId);
  }

  static void _retract(int viewId) {
    final owners = _owners[viewId];
    if (owners == null) return;
    // 拷贝一份：收环过程中回调会自己注销，直接遍历会并发修改。
    for (final retract in owners.toList(growable: false)) {
      retract();
    }
  }
}
