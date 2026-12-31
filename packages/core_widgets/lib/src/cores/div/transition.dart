import '../../../flutter_widgets.dart';
import '../../events/event.dart' show Event;
import '../../styles/style/style.dart' show Style;
import 'div.dart' show Div;
import 'element/element.dart' show DivElement, DivMotionBinding;

/// 用一个 [Div] 承载进退场动画，离场结束后才移除子树。
///
/// 首次显示时使用 [enter] 的 [Style.starting] 和 [Style.transition]，
/// 隐藏时可通过 [reverse] 倒放入场，或通过 [leave] 指定独立的退场样式。
/// 中途换向保留子树。独立的进退场关键帧每次换向都会从头播放。
///
/// 只等待根节点的字段过渡和关键帧停表，不等待子树。循环动画应放在 [child] 中。
class Transition extends StatefulWidget {
  /// 创建受 [show] 控制的进退场组件。
  const Transition({
    super.key,
    required this.show,
    required this.enter,
    this.leave,
    this.reverse = false,
    this.event,
    this.onAfterEnter,
    this.onAfterLeave,
    required this.child,
  }) : assert(!reverse || leave == null, '倒放入场和独立离场只能选择一种');

  /// 是否显示。初始为 false 时不挂载子树，也不触发离场回调。
  final bool show;

  /// 入场及显示期间的完整样式。
  final Style enter;

  /// 离场期间的完整样式。未指定且 [reverse] 为 false 时直接移除。
  final Style? leave;

  /// 沿入场曲线退回 [Style.starting]，与 [leave] 互斥。
  /// 每个字段从自己的进度倒放，不重复等待入场延迟。有限关键帧也沿原时间线返回。
  final bool reverse;

  /// 传给根 [Div] 的事件配置，例如让遮罩的空白区域透传给路由。
  final Event? event;

  /// 入场完成后调用一次。中途改为隐藏不会触发。
  final VoidCallback? onAfterEnter;

  /// 离场完成后调用一次，可在此关闭路由或移除浮层。中途重新显示不会触发。
  final VoidCallback? onAfterLeave;

  /// 离场期间保留但禁用交互的内容。
  final Widget child;

  /// 跟踪当前阶段和离场期间仍需保留的子树。
  @override
  State<Transition> createState() => _TransitionState();
}

class _TransitionState extends State<Transition> {
  final _root = GlobalKey();
  bool _present = false;
  int _phase = 0;

  DivElement? get _node => _root.currentContext as DivElement?;

  @override
  void initState() {
    super.initState();
    if (widget.show) _begin();
  }

  @override
  void didUpdateWidget(Transition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.show == widget.show) return;
    _node?.beginMotionPhase(widget.show ? widget.enter : widget.leave, reverse: widget.reverse ? !widget.show : null);
    _begin();
  }

  /// 帧末才确认结束：同一帧内可能先停旧时钟再启动新时钟，也可能直接完成。
  /// 换向使旧回调失效，运行期间只等停表通知，不逐帧轮询。
  void _begin() {
    _present = widget.show || widget.reverse || widget.leave != null;
    final phase = ++_phase;
    void check(Duration _) {
      if (!mounted || phase != _phase) return;
      if (_node?.waitForMotion(() => WidgetsBinding.instance.addPostFrameCallback(check)) ?? false) return;
      if (widget.show) {
        widget.onAfterEnter?.call();
      } else {
        if (_present) setState(() => _present = false);
        widget.onAfterLeave?.call();
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(check);
  }

  @override
  Widget build(BuildContext context) {
    if (!_present) return const SizedBox.shrink();
    return Div(
      key: _root,
      style: widget.show || widget.reverse ? widget.enter : widget.leave,
      event: widget.event,
      disabled: !widget.show,
      child: widget.child,
    );
  }
}
