part of 'drawer.dart';

/// 遮罩、过渡和拖动复用路由自身的动画进度，关闭时由 Navigator 交付结果。
class _DrawerRoute<T>({
  required final CapturedThemes themes,
  required final TextDirection textDirection,
  required final _DrawerPanel panel,
  @override required final bool barrierDismissible,
  @override required final Color barrierColor,
  required final bool ignoreModalPointer,
  @override required final DrawerScrollMode nestedScrollMode,
}) extends PopupRoute<T> with _DrawerInteraction<T> {
  @override
  AxisDirection get placement => panel.placement;

  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => Duration.zero;

  static final _spring = SpringDescription.withDampingRatio(mass: 2, stiffness: 600);
  static const _tolerance = Tolerance(velocity: double.infinity, distance: .01);

  @override
  SpringSimulation? createSimulation({required bool forward}) {
    return SpringSimulation(
      _spring,
      controller!.value,
      forward ? 1 + _tolerance.distance : -_tolerance.distance,
      forward ? 1 : -1,
      tolerance: _tolerance,
    );
  }

  @override
  Widget buildModalBarrier() => ModalScrim(
    animation: animation!,
    color: barrierColor,
    ignorePointer: ignoreModalPointer,
    onDismiss: barrierDismissible ? _tapBarrier : null,
  );

  @override
  Widget buildPage(BuildContext context, animation, secondaryAnimation) {
    // 遮罩穿透时只能监听面板内拖动，底层页面仍能滚动。
    final page = Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: Div(
        style: .new(alignment: _edge),
        child: SlideTransition(
          key: _key,
          position: Tween(begin: Offset(_edge.x, _edge.y), end: Offset.zero).animate(animation),
          child: barrierDismissible && ignoreModalPointer ? _wrap(panel) : panel,
        ),
      ),
    );
    return themes.wrap(
      // Directionality 不是 InheritedTheme。恢复打开处的排版方向，不改变物理停靠边和拖动方向。
      Directionality(
        textDirection: textDirection,
        child: PopScope<T>(
          canPop: barrierDismissible,
          child: ModalFocusScope(
            autofocus: requestFocus,
            child: barrierDismissible && !ignoreModalPointer ? _wrap(page) : page,
          ),
        ),
      ),
    );
  }
}
