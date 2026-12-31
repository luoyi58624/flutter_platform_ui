import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

/// 按住可重复触发的 Windows 按钮。短按仍在确认点击时触发一次。
/// 按压取消、移出目标、禁用或销毁时停止连发，长按结束不会追加一次普通点击。
class const WinRepeatButton({
  super.key,
  required final Object child,
  required final VoidCallback? onPressed,
  final String? semanticLabel,
  final FocusNode? focusNode,
  final Style? style,
  final Duration delay = const Duration(milliseconds: 420),
  final Duration interval = const Duration(milliseconds: 75),
}) extends StatefulWidget {
  @override
  State<WinRepeatButton> createState() => _RepeatState();
}

class _RepeatState extends State<WinRepeatButton> {
  Timer? _timer;
  bool _fired = false;
  void _begin() {
    _stop();
    assert(!widget.delay.isNegative && widget.interval > Duration.zero);
    _fired = false;
    _timer = Timer(widget.delay, () {
      _fired = true;
      _timer = Timer.periodic(widget.interval, (_) => widget.onPressed?.call());
      widget.onPressed?.call();
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _cancel() {
    _stop();
    _fired = false;
  }

  @override
  void didUpdateWidget(WinRepeatButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) _cancel();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Button(
    focusNode: widget.focusNode,
    disabled: widget.onPressed == null,
    semanticLabel: widget.semanticLabel,
    style: widget.style,
    event: widget.onPressed == null
        ? null
        : Event(
            onTapDown: (_) => _begin(),
            onTapUp: (_) => _stop(),
            onTapCancel: (_) => _cancel(),
            onPointerExit: (_) => _stop(),
            onTap: (_) {
              if (!_fired) widget.onPressed?.call();
              _fired = false;
            },
          ),
    child: widget.child,
  );
}
