part of 'menu.dart';

/// 触屏子菜单和父面板共用 Popup 的进度。子层退场时仍使用打开时的触发行。
class _MobileSubmenu extends PopupTransition {
  const _MobileSubmenu({required this.row, required this.group, required this.padding, required bool reducedMotion})
    : super(duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 200));

  static const _parentScale = .94;

  final Rect row;
  final Object group;
  final EdgeInsets padding;

  /// 只改变绘制，不重新测量父菜单，也不替换列表的焦点域和滚动位置。
  Widget buildParent(Animation<double>? animation, Widget child) {
    final progress = (animation ?? kAlwaysDismissedAnimation).drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: progress.drive(Tween(begin: 1.0, end: .65)),
      child: ScaleTransition(
        scale: progress.drive(Tween(begin: 1.0, end: _parentScale)),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final geometry = Popup.watch(context)?.geometry;
    final viewport = geometry?.panelRect ?? Rect.zero;
    final parent = geometry?.anchorRect.shift(-viewport.topLeft) ?? Rect.zero;
    final trigger = row.shift(parent.topLeft);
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
              child: CustomSingleChildLayout(
                delegate: _SubmenuLayout(trigger.shift(-padding.topLeft), parent.shift(-padding.topLeft)),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 优先贴着触发行展开，但至少在子菜单的一侧露出一块可点击返回的父菜单。
class _SubmenuLayout extends SingleChildLayoutDelegate {
  const _SubmenuLayout(this.trigger, this.parent);

  final Rect trigger;
  final Rect parent;

  /// 按父菜单退到后方的最终尺寸计算，避免跟着动画反复调整列表高度。
  /// 通常保留一行；单行面板仍略有重叠，极矮视口最多拿出三分之一。
  ({double downStart, double upEnd}) _limits(double height) {
    final half = parent.height * _MobileSubmenu._parentScale / 2;
    final top = max(0.0, parent.center.dy - half);
    final bottom = min(height, parent.center.dy + half);
    if (bottom <= top) return (downStart: 0, upEnd: height);
    final reveal = min(MobileActionStyle.rowHeight, min((bottom - top) * .9, height / 3));
    return (downStart: top + reveal, upEnd: bottom - reveal);
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final limits = _limits(constraints.maxHeight);
    // 两边都放不下时只让子菜单自身滚动，不挤掉父层的返回区域。
    return constraints.loosen().copyWith(maxHeight: max(limits.upEnd, constraints.maxHeight - limits.downStart));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = size.height - trigger.top;
    final up = below < childSize.height && trigger.bottom > below;
    final position = Offset(
      (trigger.center.dx - childSize.width / 2).clamp(0.0, max(0.0, size.width - childSize.width)),
      (up ? trigger.bottom - childSize.height : trigger.top).clamp(0.0, max(0.0, size.height - childSize.height)),
    );
    final y = position.dy;
    final limits = _limits(size.height);
    final upStart = limits.upEnd - childSize.height;
    if (y <= upStart || y >= limits.downStart) return position;

    // 原位置会遮住父层时，向能放下子菜单且移动距离更短的一侧让位。
    final fitsDown = size.height - limits.downStart >= childSize.height;
    final moveUp = upStart >= 0 && (!fitsDown || y - upStart < limits.downStart - y);
    return Offset(position.dx, moveUp ? upStart : limits.downStart);
  }

  @override
  bool shouldRelayout(_SubmenuLayout oldDelegate) => trigger != oldDelegate.trigger || parent != oldDelegate.parent;
}
