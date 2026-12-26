part of '../menu.dart';

/// 前景首行和子命令共用同一段开合动画。首行不随子命令滚动。
class _MobileFlight {
  _MobileFlight(this.branch, this.header, Animation<double> animation, this.alignment)
    : progress = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

  final _Branch branch;
  final Widget header;
  final CurvedAnimation progress;
  final Alignment alignment;

  Widget buildCard(Widget list, Widget? divider) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      header,
      Flexible(
        child: SizeTransition(
          sizeFactor: progress,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?divider,
              Flexible(child: list),
            ],
          ),
        ),
      ),
    ],
  );
}

/// 触屏子菜单和父面板共用 Popup 的进度。子层退场时仍使用打开时的触发行。
class _MobileSubmenu extends PopupTransition implements PopupExitFollower {
  const _MobileSubmenu({
    required this.flight,
    required this.group,
    required this.padding,
    required this.width,
    required bool reducedMotion,
  }) : super(
         duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 340),
         reverseDuration: reducedMotion ? Duration.zero : const Duration(milliseconds: 250),
       );

  static const _parentScale = .9;

  final _MobileFlight? flight;
  final Object group;
  final EdgeInsets padding;
  final Object? width;

  Animation<double> get progress => flight?.progress ?? kAlwaysDismissedAnimation;
  Alignment get alignment => flight?.alignment ?? Alignment.topCenter;

  /// 保持前景的展开进度和父面板缩放，只跟随触屏根菜单的淡出曲线。
  @override
  Animation<double> followExit(Animation<double> parent) =>
      parent.drive(CurveTween(curve: Interval(0, parent.value, curve: Curves.ease)));

  /// 只淡化内容，让父菜单的背景和模糊继续遮住下层页面。
  static Widget fadeContents(Animation<double>? progress, Widget child) =>
      FadeTransition(opacity: (progress ?? kAlwaysDismissedAnimation).drive(Tween(begin: 1.0, end: .4)), child: child);

  Widget buildParent(Widget child) => ScaleTransition(
    alignment: alignment,
    scale: progress.drive(Tween(begin: 1.0, end: _parentScale)),
    child: child,
  );

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) {
    final geometry = Popup.watch(context)?.geometry;
    final viewport = geometry?.panelRect ?? Rect.zero;
    final parent = geometry?.anchorRect.shift(-viewport.topLeft) ?? Rect.zero;
    final row = flight?.branch.row ?? Rect.zero;
    final t = progress.value;
    final originalWidth = parent.isEmpty ? row.width : parent.width;
    final endWidth = Style.resolveLength(width, viewport.width - padding.horizontal) ?? originalWidth;
    final w = originalWidth + (endWidth - originalWidth) * t;
    final top = parent.top + row.top * (1 - (1 - _parentScale) * t);
    // 同一锚点同时约束父面板缩放与子面板变宽，首行不会在开合过程中横向漂移。
    final left = alignment.inscribe(Size(w, 0), parent).left;
    final position = Offset(left, top) - padding.topLeft;
    // 把透明返回区也计入本条菜单链，避免一次按下同时关闭根弹窗或触发底层命令。
    return TapRegion(
      groupId: group,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ModalBarrier(onDismiss: Popup.of(context).close),
          Padding(
            padding: padding,
            child: CustomSingleChildLayout(delegate: _SubmenuLayout(position, w), child: child),
          ),
        ],
      ),
    );
  }
}

/// 首行沿父菜单的缩放轨迹移动；底部空间不足时整张卡片随展开高度向上让位。
class _SubmenuLayout extends SingleChildLayoutDelegate {
  const _SubmenuLayout(this.position, this.width);
  final Offset position;
  final double width;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen().tighten(width: width);

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    position.dx.clamp(0.0, max(0.0, size.width - childSize.width)),
    position.dy.clamp(0.0, max(0.0, size.height - childSize.height)),
  );

  @override
  bool shouldRelayout(_SubmenuLayout oldDelegate) => position != oldDelegate.position || width != oldDelegate.width;
}
