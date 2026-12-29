part of 'index.dart';

/// Transition 保留离场中的面板，结束后由宿主关闭路由或移除 OverlayEntry。
class _FloatingPanel extends StatefulWidget {
  const _FloatingPanel({
    required this.builder,
    required this.onHidden,
    this.scrim,
    this.enter = defaultEnter,
    this.reverse = false,
  });

  final Widget Function(VoidCallback close) builder;
  final VoidCallback onHidden;
  final Color? scrim;
  final Style enter;
  final bool reverse;

  // 面板用 opacity 和 transform，遮罩用 bgColor。共用过渡声明，让两者同进同退。
  static const Style defaultEnter = .new(
    opacity: 1,
    transform: .translateY(0),
    starting: .new(opacity: 0, transform: .translateY(-36)),
    transition: [
      .fields({.opacity, .transform, .bgColor}, .new(milliseconds: 400), Curves.easeOutCubic),
    ],
  );

  /// 普通弹窗与色块在入场中途关闭时，停在当前高度，原地淡出。
  static Style defaultExit(ResolvedBox frame) => .new(
    opacity: 0,
    transform: frame.transform,
    transition: const [
      .fields({.opacity, .bgColor}, .new(milliseconds: 240), Curves.easeInOut),
    ],
  );

  @override
  State<_FloatingPanel> createState() => _FloatingPanelState();
}

class _FloatingPanelState extends State<_FloatingPanel> {
  ResolvedBox? _closing;

  /// 从当前帧开始退场，重复关闭不重启动画。
  void _close(DivElement panel) {
    if (_closing != null) return;
    setState(() => _closing = panel.currentStyle.box);
  }

  @override
  Widget build(BuildContext context) {
    final show = _closing == null;
    final leave = show || widget.reverse ? null : _FloatingPanel.defaultExit(_closing!);
    final panel = SafeArea(
      minimum: const .all(20),
      child: Center(
        child: Transition(
          key: const .new('floating-panel'),
          show: show,
          enter: widget.enter,
          reverse: widget.reverse,
          leave: leave,
          onAfterLeave: widget.onHidden,
          child: Builder(builder: (context) => widget.builder(() => _close(context.div.element))),
        ),
      ),
    );
    final scrim = widget.scrim;
    if (scrim == null) return panel;

    // 只绘制遮罩渐变，空白处的点击仍由 Flutter 的 ModalBarrier 处理。
    final clear = scrim.withValues(alpha: 0);
    return Transition(
      show: show,
      reverse: widget.reverse,
      event: const .new(behavior: .deferToChild),
      enter: .new(
        bgColor: scrim,
        starting: .new(bgColor: clear),
        transition: widget.enter.transition,
      ),
      leave: leave == null ? null : .new(bgColor: clear, transition: leave.transition),
      child: panel,
    );
  }
}
