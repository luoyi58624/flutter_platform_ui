import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';

import '../../skin/index.dart';

/// Windows 光谱的布局。矩形从左到右变换色相，色轮从正右方向顺时针变换色相。
enum WinSpectrumShape { box, ring }

/// 可单独使用的色相、饱和度选择器。使用 HSV 而不是 RGB，选中白色或黑色时仍能保留色相。
///
/// [value] 中的透明度和明度原样返回。左右键每次改变 1°，上下键每次改变 1%，
/// 按住 Shift 时步长扩大到十倍。将 [onChanged] 置空即可作为只读光谱显示。
class const WinColorSpectrum({
  super.key,
  required final HSVColor value,
  required final ValueChanged<HSVColor>? onChanged,
  final WinSpectrumShape shape = .box,
  final double? height,
  final FocusNode? focusNode,
  final bool autofocus = false,
  final String semanticLabel = '色相与饱和度',
}) extends StatefulWidget {
  this : assert(height == null || height > 0 && height < double.infinity);

  @override
  State<WinColorSpectrum> createState() => _SpectrumState();
}

class _SpectrumState extends State<WinColorSpectrum> {
  FocusNode? _local;
  FocusNode get _focus => widget.focusNode ?? (_local ??= FocusNode(debugLabel: '色相与饱和度'));
  bool get _enabled => widget.onChanged != null;
  bool get _ring => widget.shape == .ring;

  @override
  void dispose() {
    _local?.dispose();
    super.dispose();
  }

  void _commit(HSVColor value) {
    if (value != widget.value) widget.onChanged?.call(value);
  }

  HSVColor _rotate(double delta) => widget.value.withHue((widget.value.hue + delta) % 360);
  String _label(HSVColor v) => '${v.hue.round()}°，${(v.saturation * 100).round()}%';

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!_enabled || event is KeyUpEvent) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed) return .ignored;
    final step = keys.isShiftPressed ? 10.0 : 1.0;
    final value = widget.value;
    final next = switch (event.logicalKey) {
      .arrowRight => _rotate(step),
      .arrowLeft => _rotate(-step),
      .arrowUp => value.withSaturation((value.saturation + step / 100).clamp(0, 1)),
      .arrowDown => value.withSaturation((value.saturation - step / 100).clamp(0, 1)),
      _ => null,
    };
    if (next == null) return .ignored;
    _commit(next);
    return .handled;
  }

  /// 与画笔使用同一圆心和半径。拖出色轮后固定在外沿，经过圆心保留原来的色相。
  void _pick(Offset at, Size size) {
    if (!_enabled || size.isEmpty) return;
    _focus.requestFocus();
    final old = widget.value;
    if (_ring) {
      final vector = at - size.center(.zero);
      final distance = vector.distance;
      final hue = distance < .001 ? old.hue : (vector.direction * 180 / math.pi) % 360;
      _commit(old.withHue(hue).withSaturation((2 * distance / size.shortestSide).clamp(0, 1)));
    } else {
      final hue = (at.dx / size.width).clamp(0.0, 1.0) * 360;
      _commit(old.withHue(hue).withSaturation((1 - at.dy / size.height).clamp(0, 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.hasBoundedWidth ? box.maxWidth : 340.0;
        final height = widget.height ?? (_ring ? width : (width * .49).clamp(115.0, 190.0));
        final size = box.constrain(.new(_ring ? math.min(width, height) : width, height));
        return Focus(
          focusNode: _focus,
          canRequestFocus: _enabled,
          autofocus: widget.autofocus,
          onKeyEvent: _key,
          child: Div(
            style: .new(
              width: size.width,
              height: size.height,
              cursor: _enabled ? SystemMouseCursors.precise : SystemMouseCursors.basic,
            ),
            semantics: .new(
              container: true,
              properties: .new(
                label: widget.semanticLabel,
                value: _label(widget.value),
                enabled: _enabled,
                hint: _enabled ? '左右键调整色相，上下键调整饱和度' : null,
                increasedValue: _enabled ? _label(_rotate(1)) : null,
                decreasedValue: _enabled ? _label(_rotate(-1)) : null,
                onIncrease: _enabled ? () => _commit(_rotate(1)) : null,
                onDecrease: _enabled ? () => _commit(_rotate(-1)) : null,
              ),
            ),
            event: !_enabled
                ? null
                : .new(
                    behavior: .opaque,
                    onTap: (e) => _pick(e.localPosition, size),
                    onDragStart: (e) => _pick(e.localPosition, size),
                    onDragUpdate: (e) => _pick(e.localPosition, size),
                  ),
            child: SizedBox.fromSize(
              size: size,
              child: CustomPaint(
                foregroundPainter: _Marker(widget.value, _ring, _focus, skin.ink),
                child: _ring ? _wheel : _plane,
              ),
            ),
          ),
        );
      },
    );
  }

  // 两层渐变只随尺寸和形状重绘。拖动时画明度遮罩与定位圈，不再重建渐变或布局定位组件。
  static const _wheel = RepaintBoundary(child: CustomPaint(painter: _Spectrum(true)));
  static const _plane = RepaintBoundary(child: CustomPaint(painter: _Spectrum(false)));
}

class _Spectrum extends CustomPainter {
  const _Spectrum(this.ring);
  final bool ring;
  static const _hues = <Color>[
    .new(0xffff0000),
    .new(0xffffff00),
    .new(0xff00ff00),
    .new(0xff00ffff),
    .new(0xff0000ff),
    .new(0xffff00ff),
    .new(0xffff0000),
  ];
  static const _white = Color(0xffffffff);
  static const _clear = Color(0x00ffffff);
  static const _stops = <double>[0, 1 / 6, 1 / 3, .5, 2 / 3, 5 / 6, 1];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint();
    if (ring) {
      final center = size.center(.zero);
      final radius = size.shortestSide * .5;
      canvas.drawCircle(center, radius, paint..shader = ui.Gradient.sweep(center, _hues, _stops));
      canvas.drawCircle(center, radius, paint..shader = ui.Gradient.radial(center, radius, const [_white, _clear]));
    } else {
      final bounds = Offset.zero & size;
      canvas.drawRect(bounds, paint..shader = ui.Gradient.linear(.zero, bounds.topRight, _hues, _stops));
      canvas.drawRect(bounds, paint..shader = ui.Gradient.linear(.zero, bounds.bottomLeft, const [_clear, _white]));
    }
  }

  @override
  bool shouldRepaint(_Spectrum oldDelegate) => ring != oldDelegate.ring;
}

class _Marker extends CustomPainter {
  _Marker(this.value, this.ring, this.focus, this.ink) : super(repaint: focus);
  final HSVColor value;
  final bool ring;
  final FocusNode focus;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    final paint = Paint();
    final center = bounds.center;
    final radius = size.shortestSide * .5;
    final inset = math.min(radius, 7.0);
    if (value.value < 1) {
      paint.color = const Color(0xff000000).withValues(alpha: 1 - value.value);
      if (ring) {
        canvas.drawCircle(center, radius, paint);
      } else {
        canvas.drawRect(bounds, paint);
      }
    }
    paint.style = .stroke;
    if (focus.hasFocus && radius > 1) {
      paint
        ..color = ink
        ..strokeWidth = 2;
      if (ring) {
        canvas.drawCircle(center, radius - 1, paint);
      } else {
        canvas.drawRect(bounds.deflate(1), paint);
      }
    }
    final marker = ring
        ? center + Offset.fromDirection(value.hue * math.pi / 180, math.min(radius - inset, radius * value.saturation))
        : Offset(
            (size.width * value.hue / 360).clamp(inset, size.width - inset),
            (size.height * (1 - value.saturation)).clamp(inset, size.height - inset),
          );
    if (inset < 2) return;
    canvas.drawCircle(
      marker,
      inset - 1.5,
      paint
        ..color = const .new(0x99000000)
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      marker,
      inset - 1.5,
      paint
        ..color = const .new(0xffffffff)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_Marker oldDelegate) =>
      focus != oldDelegate.focus ||
      ink != oldDelegate.ink ||
      ring != oldDelegate.ring ||
      value.hue != oldDelegate.value.hue ||
      value.saturation != oldDelegate.value.saturation ||
      value.value != oldDelegate.value.value;
}
