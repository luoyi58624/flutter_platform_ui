part of 'index.dart';

/// Div 负责进退场。完全透明后，由宿主关闭路由或移除 OverlayEntry。
class _FloatingPanel extends StatefulWidget {
  const _FloatingPanel({
    required this.builder,
    required this.onHidden,
    this.scrim,
    this.enter = defaultEnter,
    this.exit = defaultExit,
  });

  final Widget Function(VoidCallback close) builder;
  final VoidCallback onHidden;
  final Color? scrim;
  final Style enter;
  final Style Function(ResolvedBox frame) exit;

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
  Style? _exit;

  /// 从当前帧开始退场，重复关闭不重启动画。
  void _close(DivElement panel) {
    if (_exit != null) return;
    setState(() => _exit = widget.exit(panel.currentStyle.box));

    // 监听真实样式帧，不用定时器猜测移除时机。首帧就关闭时可能已经透明。
    void finishIfHidden() {
      if (panel.currentStyle.box.opacity != 0) return;
      panel.styleChanges.removeListener(finishIfHidden);
      widget.onHidden();
    }

    panel.styleChanges.addListener(finishIfHidden);
    finishIfHidden();
  }

  @override
  Widget build(BuildContext context) {
    final motion = _exit ?? widget.enter;
    final panel = SafeArea(
      minimum: const .all(20),
      child: Center(
        child: Div(
          key: const .new('floating-panel'),
          disabled: _exit != null,
          style: motion,
          child: Builder(builder: (context) => widget.builder(() => _close(context.div.element))),
        ),
      ),
    );
    final scrim = widget.scrim;
    if (scrim == null) return panel;

    // 只绘制遮罩渐变，空白处的点击仍由 Flutter 的 ModalBarrier 处理。
    final clear = scrim.withValues(alpha: 0);
    return Div(
      event: const .new(behavior: .deferToChild),
      style: .new(
        bgColor: _exit == null ? scrim : clear,
        starting: .new(bgColor: clear),
        transition: motion.transition,
      ),
      child: panel,
    );
  }
}
