import 'package:flutter/widgets.dart';

import '../../../div/style/style.dart' show ElTransition;
import '../index.dart' show ElSelectionBehavior, ElSelectionMagnifier;
import 'magnifier_motion.dart';
import 'transition.dart';

/// 共用放大镜显隐与跟随，宿主只负责放置返回的全局矩形。
class SelectionMagnifier extends StatefulWidget {
  /// info 为 null 时保留末次几何完成退场，再向 builder 交付 null。
  const SelectionMagnifier({
    super.key,
    required this.info,
    required this.behavior,
    required this.builder,
    this.transition,
    this.trackPointerImmediately = false,
  });

  /// 当前拖动的全局几何，null 表示结束拖动。
  final MagnifierInfo? info;

  /// 外观与进退场时长。
  final ElSelectionBehavior behavior;
  final ElTransition? transition;
  final bool trackPointerImmediately;

  /// 放置视觉并同步遮挡范围，null 时必须清除两者。
  final Widget Function(BuildContext context, ElSelectionMagnifier? magnifier) builder;

  @override
  State<SelectionMagnifier> createState() => _SelectionMagnifierState();
}

class _SelectionMagnifierState extends State<SelectionMagnifier> with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  MagnifierInfo? _info;
  int _motionSession = 0;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: widget.behavior.magnifierDuration)
      ..addStatusListener(_handleStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && widget.info == null && _info != null) {
      setState(() => _info = null);
    }
  }

  @override
  void didUpdateWidget(SelectionMagnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    _animation.duration = widget.behavior.magnifierDuration;
    final candidate = widget.info ?? _info;
    if (candidate != null && widget.behavior.buildMagnifier(context, candidate, animationValue: 1) == null) {
      // 无外观即无进退场、跟随和遮挡，后续重新提供外观时从新位置开始。
      _info = null;
      _animation.stop();
      _animation.value = 0;
      return;
    }
    if (widget.info case final info?) {
      final opening = _info == null || _animation.status == AnimationStatus.reverse;
      _info = info;
      if (opening) {
        // 退场未结束又起拖时，不从上次手指位置平移到新的起点。
        _motionSession++;
        _setVisible(true);
      }
    } else if (_info != null) {
      if (_animation.isDismissed) {
        _info = null;
      } else {
        _setVisible(false);
      }
    }
  }

  void _setVisible(bool visible) {
    if (widget.transition case final transition?) {
      transition.animateVisibility(_animation, visible: visible);
    } else if (visible) {
      _animation.forward();
    } else {
      _animation.reverse();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final info = _info;
      if (info == null) return widget.builder(context, null);
      Widget place(BuildContext context, MagnifierInfo? info) => widget.builder(
        context,
        info == null ? null : widget.behavior.buildMagnifier(context, info, animationValue: _animation.value),
      );
      if (widget.trackPointerImmediately) return place(context, info);
      return SelectionMagnifierMotion(
        key: ValueKey(_motionSession),
        info: info,
        transition: widget.transition,
        duration: widget.behavior.magnifierMovementDuration,
        curve: widget.behavior.magnifierMovementCurve,
        trackHorizontal: widget.behavior.magnifierTrackHorizontal,
        builder: place,
      );
    },
  );
}
