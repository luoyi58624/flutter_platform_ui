import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// 路由和提示服务使用的进退场动画；未接入服务的动画登记时直接显示终态。
class ElOverlayTransition extends StatefulWidget {
  /// 时长与曲线由品牌决定，builder 按进度构建外观。
  const ElOverlayTransition({super.key, required this.duration, this.reverseDuration, required this.builder});

  /// 进场时长。
  final Duration duration;

  /// 退场时长，省略时与进场相同。
  final Duration? reverseDuration;

  /// 按 0 到 1 的进度构建外观；拿到的是控制器本身，跟手拖动等交互可直接改写进度。
  final Widget Function(BuildContext context, AnimationController animation) builder;

  @override
  State<ElOverlayTransition> createState() => _ElOverlayTransitionState();
}

class _ElOverlayTransitionState extends State<ElOverlayTransition> with SingleTickerProviderStateMixin {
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
  void didUpdateWidget(ElOverlayTransition oldWidget) {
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

  /// 让内容中的 ElOverlayTransition 登记到这里。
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

class _Scope extends InheritedWidget {
  const _Scope({required this.transitions, required super.child});

  final OverlayTransitions transitions;

  @override
  bool updateShouldNotify(_Scope oldWidget) => !identical(transitions, oldWidget.transitions);
}
