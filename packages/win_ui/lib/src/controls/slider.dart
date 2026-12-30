import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show Slider;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/style.dart' show LinearGradient, SliderBuilder;
import 'package:core_widgets/flutter_widgets.dart';

import 'skin.dart';

/// Windows 单值滑块。经典对话框用尖角游标和凹槽，现代设置用填充轨道和圆头游标。
/// 除外观外，键盘、读屏、拖动预览与提交均由基础滑块管理。
class const WinSlider({
  super.key,
  required final double value,
  required final ValueChanged<double>? onChanged,
  final ValueChanged<double>? onChangeEnd,
  final double min = 0,
  final double max = 100,
  final double? step,

  /// 设为 true 时，拖动只在滑块内预览，松手才触发 [onChanged]。键盘调节仍逐档提交。
  final bool commitOnEnd = false,
  final Color? color,
  final bool showValue = true,
  final Axis orientation = .horizontal,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _surface(
    context,
    orientation,
    color,
    showValue,
    (builder) => base.Slider<double>(
      value: value,
      min: min,
      max: max,
      step: step,
      commitOnEnd: commitOnEnd,
      focusNode: focusNode,
      disabled: onChanged == null,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      orientation: orientation,
      builder: builder,
    ),
  );

  /// 单值和区间共用游标、焦点框、提示与 DPI 规则。端点选择与拖动仍只由基础滑块处理。
  static Widget _surface(
    BuildContext context,
    Axis orientation,
    Color? color,
    bool showValue,
    Widget Function(SliderBuilder) build, {
    bool range = false,
  }) {
    final skin = ControlSkin.of(context);
    final vertical = orientation == .vertical;
    final dpr = skin.classic ? MediaQuery.maybeDevicePixelRatioOf(context) ?? 1 : 1.0;
    final motion = !skin.classic && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final accent = skin.contrast ? skin.ink : color ?? (skin.classic ? skin.hotEdge : skin.accent);
    final rail = skin.contrast ? skin.muted : Color(skin.dark ? 0xff888888 : 0xff9a9a9a);
    // 窗口里的凹槽比端点行程多出半个游标。它属于整块表面，数值变化不更新轨道宽度。
    return CustomPaint(
      painter: skin.classic ? _TrackBar(dpr, vertical, skin.dark) : null,
      child: build(
        (_, state) => .new(
          trackHeight: skin.aero ? 4 : 2,
          thumbSize: skin.classic ? (dpr < 1.5 ? 27 : 39) / dpr : 24,
          minHeight: skin.classic ? 24 : 32,
          settleDuration: motion ? const .new(milliseconds: 80) : .zero,
          style: .new(
            cursor: SystemMouseCursors.basic,
            opacity: state.disabled && !skin.classic && !skin.contrast ? .45 : 1,
            // 区间端点各有自己的 Focus。外框声明焦点变体会凭空多出第三个 Tab 落点。
            onFocusVisible: range ? null : skin.innerFocus,
          ),
          rail: skin.classic ? null : Div(style: .new(bgColor: rail)),
          fill: skin.classic && !range ? null : Div(style: .new(bgColor: state.disabled ? rail : accent)),
          thumbBuilder: (_, index) {
            Widget mark(Widget child) =>
                range && state.isThumbFocused(index) ? Div(style: skin.innerFocus, child: child) : child;
            final hovered = state.isThumbHovered(index);
            final pressed = state.isThumbPressed(index);
            if (skin.classic) {
              final tone = pressed || state.disabled
                  ? Color(skin.dark ? 0xff666666 : 0xffcccccc)
                  : hovered
                  ? Color(skin.dark ? 0xfff5f5f5 : 0xff171717)
                  : accent;
              return mark(CustomPaint(painter: _TrackBar(dpr, vertical, skin.dark, thumb: tone)));
            }
            final tone = state.disabled
                ? rail
                : pressed
                ? skin.muted
                : hovered
                ? skin.ink
                : accent;
            return mark(CustomPaint(painter: _Thumb(tone, vertical, skin.aero && !skin.contrast)));
          },
          valueLabelBuilder: !showValue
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
        ),
      ),
    );
  }
}

/// 双游标区间滑块。两个端点分别可用 Tab 和方向键调整；[values] 从小到大排列。
/// [commitOnEnd] 让昂贵的筛选或图表只在松开时提交，拖动时仍会在本地预览。
class const WinRangeSlider({
  super.key,
  required final List<double> values,
  required final ValueChanged<List<double>>? onChanged,
  final ValueChanged<List<double>>? onChangeEnd,
  final double min = 0,
  final double max = 100,
  final double? step,
  final bool disableSwap = true,
  final bool commitOnEnd = false,
  final Color? color,
  final bool showValue = true,
  final Axis orientation = .horizontal,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    assert(values.length == 2, '区间滑块需要两个端点');
    return WinSlider._surface(
      context,
      orientation,
      color,
      showValue,
      (builder) => base.Slider<List<double>>.range(
        value: values,
        min: min,
        max: max,
        step: step,
        focusNode: focusNode,
        disabled: onChanged == null,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
        orientation: orientation,
        disableSwap: disableSwap,
        commitOnEnd: commitOnEnd,
        builder: builder,
      ),
      range: true,
    );
  }
}

/// 视觉厚度独立于拖动命中框，不用在端点每次移动时重建居中、限宽和装饰节点。
class _Thumb extends CustomPainter {
  _Thumb(this.tone, this.vertical, this.aero);

  final Color tone;
  final bool vertical, aero;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromCenter(
      center: size.center(.zero),
      width: vertical ? size.width : 8,
      height: vertical ? 8 : size.height,
    );
    final paint = Paint()..color = tone;
    if (aero) {
      paint.shader = LinearGradient(
        angle: 90,
        colors: [Color.lerp(tone, const .new(0xffffffff), .52)!, tone],
      ).createShader(bounds);
    }
    canvas.drawRRect(.fromRectAndRadius(bounds, .circular(aero ? 1 : 4)), paint);
  }

  @override
  bool shouldRepaint(_Thumb old) => tone != old.tone || vertical != old.vertical || aero != old.aero;
}

/// Win32 的滑块游标有两套物理大小，轨道厚度则随 DPI 连续变化。
/// 游标由基础 Slider 定位，绘制不再按 value 自行换算（包括 RTL、步进和拖动预览）。
class _TrackBar extends CustomPainter {
  _TrackBar(this.dpr, this.vertical, this.dark, {this.thumb});

  final double dpr;
  final bool vertical, dark;
  final Color? thumb;

  static final _small = _pointer(11, 19, 5);
  static final _large = _pointer(15, 28, 6.75);

  static Path _pointer(double width, double height, double tip) => Path()
    ..lineTo(width, 0)
    ..lineTo(width, height - tip)
    ..lineTo(width - tip, height)
    ..lineTo(tip, height)
    ..lineTo(0, height - tip)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final large = dpr >= 1.5;
    final width = (vertical ? size.height : size.width) * dpr;
    final height = (vertical ? size.width : size.height) * dpr;
    // 系统在 150% 切换图元，此后不继续放大；过高的密度下不把顶部移出命中框。
    final origin = height / 2 - math.min(12 * dpr, large ? 21.5 : 15.5);
    canvas.save();
    final inset = (width - (large ? 15 : 11)) / 2;
    if (thumb != null) {
      // 任意预览值的中心不一定落在整像素。只修正游标的绘制坐标，不量化拖动或读屏值。
      final m = canvas.getTransform();
      if (m[0] > 0 && m[5] > 0 && m[1] == 0 && m[4] == 0) {
        final x = m[12] * dpr / m[0] + (vertical ? origin + 2 : inset);
        final y = m[13] * dpr / m[5] + (vertical ? inset : origin + 2);
        // 画布回读的矩阵可能把 132.5 写成 132.499996，半像素向同一边取整。
        const tolerance = 1e-4;
        if (x.isFinite && y.isFinite) {
          canvas.translate(((x + tolerance).round() - x) / dpr, ((y + tolerance).round() - y) / dpr);
        }
      }
    }
    if (vertical) {
      canvas.translate(0, size.height);
      canvas.rotate(-math.pi / 2);
    }
    canvas.scale(1 / dpr);
    final paint = Paint();
    if (thumb case final color?) {
      canvas.translate(inset, origin + 2);
      canvas.drawPath(large ? _large : _small, paint..color = color);
    } else {
      final end = large ? 11.0 : 8.0;
      final rail = Rect.fromLTWH(
        end,
        origin.round() + (large ? 12.0 : 8.0),
        width - end * 2,
        (4 * dpr).roundToDouble(),
      );
      if (!rail.isEmpty) {
        paint.isAntiAlias = false;
        canvas.drawRect(rail, paint..color = .new(dark ? 0xff656565 : 0xffd6d6d6));
        if (rail.shortestSide > 2) {
          canvas.drawRect(rail.deflate(1), paint..color = .new(dark ? 0xff414141 : 0xffe7eaea));
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrackBar old) =>
      dpr != old.dpr || vertical != old.vertical || dark != old.dark || thumb != old.thumb;
}
