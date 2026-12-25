part of 'focus.dart';

/// 只检查恢复焦点和滚动共用的挂载条件，不把离开视口误判为隐藏。
abstract final class _FocusTarget {
  static RenderObject? renderOf(FocusNode node) {
    final context = node.context;
    if (node.parent == null || context == null || !context.mounted) return null;
    var active = true;
    assert(() {
      if (context is Element) active = context.debugIsActive;
      return true;
    }());
    if (!active) return null;
    final render = context.findRenderObject();
    if (render == null || !render.attached) return null;
    for (RenderObject? item = render; item != null; item = item.parent) {
      if (item is RenderOffstage && item.offstage) return null;
    }
    return render;
  }
}
