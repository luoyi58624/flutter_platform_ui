import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../skin/index.dart';

/// 条形随阅读方向往返，环形按外径计算笔宽。
class IosProgressState extends ProgressState {
  @override
  Style buildDefaultStyle() {
    final local = super.buildDefaultStyle();
    if (widget.shape == .line) {
      return Style(height: ControlSkin.of(context).trackThickness, borderRadius: .circular(999)).merge(local);
    }
    return local.width == null && local.height == null ? local.copyWith(width: 44) : local;
  }

  @override
  double strokeWidth(double size) => widget.strokeWidth ?? (size * .085).clamp(.5, 6.0);

  @override
  Duration get duration => widget.duration ?? const .new(milliseconds: 230);

  @override
  ProgressMotion get motion => widget.motion ?? .bounce;

  @override
  (Color, Color, Color) get colors {
    final vars = Div.of(context);
    final tint = widget.color ?? vars.primary;
    final high = MediaQuery.highContrastOf(context);
    return (
      tint,
      widget.trackColor ??
          vars.textColor.withValues(
            alpha: high
                ? .28
                : vars.isDark
                ? .2
                : .12,
          ),
      widget.bufferColor ?? tint.withValues(alpha: high ? .55 : .32),
    );
  }
}
