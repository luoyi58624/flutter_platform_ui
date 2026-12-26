import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' hide Animation;
import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show kTouchSlop;

/// 跟随路由进度的模态遮罩。能否点击关闭与是否拦截底层指针互相独立。
@internal
class const ModalScrim({
  super.key,
  required final Animation<double> animation,
  required final Color color,
  final Curve curve = Curves.decelerate,
  final double blur = 0,
  final bool ignorePointer = false,
  final VoidCallback? onDismiss,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      return Div(
        style: Style(
          bgColor: color.withValues(alpha: color.a * t),
          backdropFilter: blur > 0 ? Filter(blur: blur * t) : null,
          pointerEvents: ignorePointer ? .none : null,
        ),
        event: ignorePointer || onDismiss == null
            ? null
            : Event(
                config: const EventConfig(tapCancelDistance: kTouchSlop),
                onTap: (_) => onDismiss!(),
              ),
        child: child,
      );
    },
    child: const SizedBox.expand(),
  );
}
