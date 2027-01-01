import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show internal;

/// 路由和提示服务使用的进退场动画；未接入服务的动画登记时直接显示终态。
///
/// 时长与曲线由品牌决定，builder 按进度构建外观。
class const OverlayTransition({
  super.key,

  /// 进场时长。
  required final Duration duration,

  /// 退场时长，省略时与进场相同。
  final Duration? reverseDuration,

  /// 按 0 到 1 的进度构建外观；拿到的是控制器本身，跟手拖动等交互可直接改写进度。
  required final Widget Function(BuildContext context, AnimationController animation) builder,
}) extends StatefulWidget {
  @override
  State<OverlayTransition> createState() => _OverlayTransitionState();
}

class _OverlayTransitionState extends State<OverlayTransition> with SingleTickerProviderStateMixin {
  OverlayTransitions? _transitions;
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.reverseDuration,
    value: _transitions == null ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.dependOnInheritedWidgetOfExactType<_Scope>()?.transitions;
    if (identical(next, _transitions)) return;
    _transitions?._controllers.remove(_controller);
    _transitions = next;
    if (next == null) {
      _controller.value = 1;
    } else {
      next._controllers.add(_controller);
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(OverlayTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller
      ..duration = widget.duration
      ..reverseDuration = widget.reverseDuration;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);

  @override
  void dispose() {
    _transitions?._controllers.remove(_controller);
    _controller.dispose();
    super.dispose();
  }
}

/// 一次挂载内登记的进退场动画，弹层关闭时等它们全部退场。
@internal
final class OverlayTransitions {
  final _controllers = <AnimationController>{};

  /// 让内容中的 OverlayTransition 登记到这里。
  Widget wrap(Widget child) => _Scope(transitions: this, child: child);

  /// 从当前进度退场到底还需的最长时长，拖动关闭等已归零的动画不再占用时间。
  Duration get remaining => _controllers.fold(Duration.zero, (longest, controller) {
    final remaining = (controller.reverseDuration ?? controller.duration ?? Duration.zero) * controller.value;
    return remaining > longest ? remaining : longest;
  });

  /// 退场中途再次打开时从当前进度重新进场。
  void forward() {
    for (final controller in _controllers) {
      controller.forward();
    }
  }

  /// 播放全部退场；动画所在组件先被卸载时直接结束。
  Future<void> reverse() => Future.wait([
    for (final controller in _controllers.toList()) controller.reverse().orCancel.onError<TickerCanceled>((_, _) {}),
  ]);
}

class const _Scope({required final OverlayTransitions transitions, required super.child}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_Scope oldWidget) => !identical(transitions, oldWidget.transitions);
}
