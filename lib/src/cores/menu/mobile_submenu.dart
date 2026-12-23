part of 'menu.dart';

/// 触屏子菜单和父面板共用 Popup 的进度。子层退场时仍使用打开时的触发行。
class _MobileSubmenu extends PopupTransition {
  const _MobileSubmenu({required this.row, required this.group, required this.padding, required bool reducedMotion})
    : super(duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 200));

  final Rect row;
  final Object group;
  final EdgeInsets padding;

  /// 只改变绘制，不重新测量父菜单，也不替换列表的焦点域和滚动位置。
  Widget buildParent(Animation<double>? animation, Widget child) {
    final progress = (animation ?? kAlwaysDismissedAnimation).drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: progress.drive(Tween(begin: 1.0, end: .65)),
      child: ScaleTransition(scale: progress.drive(Tween(begin: 1.0, end: .94)), child: child),
    );
  }

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final geometry = Popup.watch(context)?.geometry;
    final viewport = geometry?.panelRect ?? Rect.zero;
    final trigger = row.shift((geometry?.anchorRect.topLeft ?? Offset.zero) - viewport.topLeft);
    final origin = viewport.isEmpty
        ? Alignment.center
        : Alignment(2 * trigger.center.dx / viewport.width - 1, 2 * trigger.center.dy / viewport.height - 1);
    final t = Curves.easeOutCubic.transform(animation.value);
    // 把透明返回区也计入本条菜单链，避免一次按下同时关闭根弹窗或触发底层命令。
    return TapRegion(
      groupId: group,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ModalBarrier(onDismiss: Popup.of(context).close),
          Div(
            style: Style(opacity: t, transform: Transform.scale(.84 + .16 * t), transformOrigin: origin),
            child: Padding(
              padding: padding,
              child: CustomSingleChildLayout(delegate: _SubmenuLayout(trigger.shift(-padding.topLeft)), child: child),
            ),
          ),
        ],
      ),
    );
  }
}

/// 先从触发行向下覆盖，放不下时向上；两侧都不足时在安全范围内平移。
class _SubmenuLayout extends SingleChildLayoutDelegate {
  const _SubmenuLayout(this.trigger);

  final Rect trigger;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = size.height - trigger.top;
    final up = below < childSize.height && trigger.bottom > below;
    return Offset(
      (trigger.center.dx - childSize.width / 2).clamp(0.0, max(0.0, size.width - childSize.width)),
      (up ? trigger.bottom - childSize.height : trigger.top).clamp(0.0, max(0.0, size.height - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_SubmenuLayout oldDelegate) => trigger != oldDelegate.trigger;
}
