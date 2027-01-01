import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show ThemeType;
import 'slider.dart' show SliderState;

/// 默认滑块的外观，不参与其他平台的绘制。
class DefaultSliderState<D> extends SliderState<D> {
  /// 仅在没有自定义构建器时绘制默认轨道和端点。
  @override
  SliderStyle buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final view = StyleContext(context);
    final Color accent = theme.color ?? view.getVar<Color>(ThemeType.primary) ?? const .new(0xff409eff);
    final radius = BorderRadius.circular(base.trackHeight / 2);
    Div track(Color color) => .new(
      style: .new(bgColor: color, borderRadius: radius),
    );
    return .new(
      style: const Style(
        cursor: SystemMouseCursors.click,
        onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
      ).merge(base.style),
      minHeight: base.minHeight,
      trackHeight: base.trackHeight,
      thumbSize: base.thumbSize,
      settleDuration: base.settleDuration,
      settleCurve: base.settleCurve,
      markBuilder: base.markBuilder,
      valueLabelBuilder: base.valueLabelBuilder,
      rail: track(accent.withValues(alpha: .15)),
      buffer: track(accent.withValues(alpha: .32)),
      fill: track(accent),
      thumbBuilder: (_, index) => Div(
        style: .new(
          bgColor: const .new(0xffffffff),
          borderRadius: .circular(base.thumbSize / 2),
          border: .all(borderWidth: 2, borderColor: accent),
          outline: isThumbFocused(index)
              ? .new(outlineWidth: 2, outlineOffset: 2, outlineColor: accent)
              : isThumbPressed(index) || isThumbHovered(index)
              ? .new(outlineWidth: 5, outlineColor: accent.withValues(alpha: isThumbPressed(index) ? .2 : .12))
              : null,
        ),
      ),
    );
  }
}
