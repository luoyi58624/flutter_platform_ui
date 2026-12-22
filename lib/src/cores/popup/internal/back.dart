part of '../index.dart';

/// ModalRoute 会广播返回事件，因此同一路由的所有弹窗共用一个拦截入口。
class _PopupBackStack extends PopEntry<Object?> {
  _PopupBackStack(this.route);

  static final _stacks = Expando<_PopupBackStack>();
  // 同一帧的构建顺序不一定等于 OverlayPortal.show 的顺序。
  static int sequence = 0;

  final ModalRoute<Object?> route;
  final _popups = <ElPopupState>{};

  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(false);

  static _PopupBackStack add(ModalRoute<Object?> route, ElPopupState popup) {
    final stack = _stacks[route] ??= _PopupBackStack(route);
    if (stack._popups.isEmpty) route.registerPopEntry(stack);
    stack._popups.add(popup);
    return stack;
  }

  void remove(ElPopupState popup) {
    _popups.remove(popup);
    if (_popups.isNotEmpty) return;
    route.unregisterPopEntry(this);
    _stacks[route] = null;
    canPopNotifier.dispose();
  }

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (didPop) return;
    ElPopupState? top;
    for (final popup in _popups) {
      if (popup.isOpen && (top == null || popup._openOrder > top._openOrder)) top = popup;
    }
    top?.close();
  }
}
