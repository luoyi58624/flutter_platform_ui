import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show SliderState;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/style.dart' show LinearGradient, SliderStyle, Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// Windows 单值和区间滑块共用端点、焦点框、提示和 DPI 规则。
class WinSliderState<D> extends SliderState<D> {
  @override
  Widget build(BuildContext context) {
    final child = super.build(context);
    final skin = ControlSkin.of(context);
    if (!skin.classic || widget.builder != null || theme.builder != null) return child;
    // 凹槽比端点行程多出半个游标，必须相对整块控件绘制。
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    return CustomPaint(painter: _TrackBar(dpr, widget.orientation == .vertical, skin.dark), child: child);
  }

  @override
  SliderStyle buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final range = widget.isRange;
    final skin = ControlSkin.of(context);
    final vertical = widget.orientation == .vertical;
    final dpr = skin.classic ? MediaQuery.maybeDevicePixelRatioOf(context) ?? 1 : 1.0;
    final motion = !skin.classic && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final accent = skin.contrast ? skin.ink : theme.color ?? (skin.classic ? skin.hotEdge : skin.accent);
    final rail = skin.contrast ? skin.muted : Color(skin.dark ? 0xff888888 : 0xff9a9a9a);
    return .new(
      trackHeight: theme.trackHeight ?? (skin.aero ? _AeroThumb.trackHeight : _Thumb.trackHeight),
      thumbSize: theme.thumbSize?.shortestSide ?? (skin.classic ? (dpr < 1.5 ? 27 : 39) / dpr : 24),
      minHeight: theme.height ?? (skin.classic ? 24 : 32),
      settleDuration: motion ? theme.settleDuration ?? const .new(milliseconds: 80) : .zero,
      settleCurve: base.settleCurve,
      style: Style(
        cursor: SystemMouseCursors.basic,
        opacity: disabled && !skin.classic && !skin.contrast ? .45 : 1,
        // 区间端点各有自己的 Focus。外框声明焦点变体会凭空多出第三个 Tab 落点。
        onFocusVisible: range ? null : skin.innerFocus,
      ).merge(base.style),
      rail: skin.classic ? null : Div(style: .new(bgColor: rail)),
      fill: skin.classic && !range ? null : Div(style: .new(bgColor: disabled ? rail : accent)),
      thumbBuilder: (_, index) {
        Widget mark(Widget child) => range && isThumbFocused(index) ? Div(style: skin.innerFocus, child: child) : child;
        final hovered = isThumbHovered(index);
        final pressed = isThumbPressed(index);
        if (skin.classic) {
          final tone = pressed || disabled
              ? Color(skin.dark ? 0xff666666 : 0xffcccccc)
              : hovered
              ? Color(skin.dark ? 0xfff5f5f5 : 0xff171717)
              : accent;
          return mark(CustomPaint(painter: _TrackBar(dpr, vertical, skin.dark, thumb: tone)));
        }
        final tone = disabled
            ? rail
            : pressed
            ? skin.muted
            : hovered
            ? skin.ink
            : accent;
        return mark(
          CustomPaint(painter: skin.aero && !skin.contrast ? _AeroThumb(tone, vertical) : _Thumb(tone, vertical)),
        );
      },
      valueLabelBuilder: widget.valueLabelDisplay == .off
          ? null
          : (_, _, text) => Div(
              style: .new(transform: vertical ? const .translate(34, 0) : const .translate(0, -30)),
              child: Div(
                style: .new(
                  bgColor: skin.paper,
                  border: .all(borderColor: skin.edge),
                ),
                child: Padding(
                  padding: const .symmetric(horizontal: 7, vertical: 3),
                  child: Text(text, style: .new(fontSize: 12, color: skin.ink)),
                ),
              ),
            ),
    );
  }
}

// 命中盒由基础滑块分配，滑块图案始终沿轨道居中。
extension on Size {
  Rect _thumbBounds(bool vertical) =>
      .fromCenter(center: center(.zero), width: vertical ? width : 8, height: vertical ? 8 : height);
}
