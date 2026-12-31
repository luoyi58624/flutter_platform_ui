import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, KeyEventDetails;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 星级评分。允许半星时整个输入、预览和辅助操作使用相同步长。
/// 再次点击同一分数可以清除；只读展示传空 [onChanged]。
class const WinRatingControl({
  super.key,
  required final double value,
  required final ValueChanged<double>? onChanged,
  final int count = 5,
  final double size = 24,
  final bool allowHalf = false,
  final bool clearable = true,
  final String semanticLabel = '评分',
  final FocusNode? focusNode,
  final bool autofocus = false,
}) extends StatefulWidget {
  this : assert(count > 0), assert(value >= 0 && value <= count), assert(size > 0 && size < double.infinity);

  @override
  State<WinRatingControl> createState() => _RatingState();
}

class _RatingState extends State<WinRatingControl> {
  final _preview = ValueNotifier<double?>(null);

  double get _step => widget.allowHalf ? .5 : 1;
  double _limit(double value) => value.clamp(widget.clearable ? 0.0 : _step, widget.count.toDouble());
  String _label(double value) => value == 0 ? '未评分' : '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} 星';

  @override
  void didUpdateWidget(WinRatingControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count != oldWidget.count || widget.allowHalf != oldWidget.allowHalf || widget.onChanged == null) {
      _preview.value = null;
    }
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  void _commit(double value) {
    _preview.value = null;
    final next = _limit(value);
    if (next != widget.value) widget.onChanged?.call(next);
  }

  void _key(KeyEventDetails e) {
    final rtl = Directionality.of(context) == .rtl;
    final next = switch (e.logicalKey) {
      .home => 0.0,
      .end => widget.count.toDouble(),
      .delete || .backspace when widget.clearable => 0.0,
      .arrowUp => widget.value + _step,
      .arrowDown => widget.value - _step,
      .arrowRight => widget.value + (rtl ? -_step : _step),
      .arrowLeft => widget.value + (rtl ? _step : -_step),
      _ => null,
    };
    if (next == null) return;
    e.preventDefault();
    e.stopPropagation();
    _commit(next);
  }

  @override
  Widget build(BuildContext context) {
    final s = ControlSkin.of(context);
    final rtl = Directionality.of(context) == .rtl;
    final value = widget.value;
    final up = _limit(value + _step), down = _limit(value - _step);
    final enabled = widget.onChanged != null;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.constrainWidth(widget.size * widget.count);
        final step = width / widget.count;
        double at(double x) {
          if (step == 0) return value;
          final units = ((rtl ? width - x : x) / step / _step).ceil();
          return math.max(_step, _limit(units * _step));
        }

        // 指针只改变画笔，不在评分时重建每颗星或重新测量整行。
        return Div(
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          disabled: !enabled,
          style: .new(
            width: width,
            height: widget.size,
            alignment: .centerLeft,
            cursor: SystemMouseCursors.basic,
            onFocusVisible: s.innerFocus,
          ),
          event: !enabled
              ? null
              : .new(
                  behavior: .opaque,
                  onPointerEnter: (e) => _preview.value = at(e.localPosition.dx),
                  onPointerHover: (e) => _preview.value = at(e.localPosition.dx),
                  onPointerExit: (_) => _preview.value = null,
                  onTap: (e) {
                    final next = at(e.localPosition.dx);
                    _commit(widget.clearable && next == value ? 0 : next);
                  },
                  onKeyDown: _key,
                  onKeyRepeat: _key,
                ),
          semantics: .new(
            container: true,
            properties: .new(
              label: widget.semanticLabel,
              value: _label(value),
              enabled: enabled,
              slider: enabled,
              increasedValue: enabled && up > value ? _label(up) : null,
              decreasedValue: enabled && down < value ? _label(down) : null,
              onIncrease: enabled && up > value ? () => _commit(up) : null,
              onDecrease: enabled && down < value ? () => _commit(down) : null,
            ),
          ),
          child: CustomPaint(size: .new(width, widget.size), painter: _Stars(_preview, value, widget.count, rtl, s)),
        );
      },
    );
  }
}

/// 单个归一化轮廓在所有评分行复用；只有非整数值才需要裁剪中间一颗星。
class _Stars extends CustomPainter {
  _Stars(this.preview, this.value, this.count, this.rtl, this.skin) : super(repaint: preview);
  final ValueNotifier<double?> preview;
  final double value;
  final int count;
  final bool rtl;
  final ControlSkin skin;

  static final _star = _path();
  static Path _path() {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = i * math.pi / 5;
      final radius = i.isEven ? .45 : .21;
      final x = .5 + math.sin(angle) * radius, y = .52 - math.cos(angle) * radius;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final step = size.width / count;
    final side = math.min(step, size.height);
    final active = preview.value ?? value;
    final paint = Paint()
      ..strokeWidth = 1.2 / side
      ..strokeJoin = .round;
    final ink = preview.value == null ? skin.stroke : skin.link;
    canvas.save();
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.translate((step - side) / 2, (size.height - side) / 2);
    canvas.scale(side);
    for (var i = 0; i < count; i++) {
      final fraction = active - i;
      if (fraction < 1) {
        canvas.drawPath(
          _star,
          paint
            ..style = .stroke
            ..color = skin.muted,
        );
      }
      if (fraction > 0) {
        if (fraction < 1) {
          canvas.save();
          canvas.clipRect(.fromLTWH(0, 0, fraction, 1));
        }
        canvas.drawPath(
          _star,
          paint
            ..style = .fill
            ..color = ink,
        );
        if (fraction < 1) canvas.restore();
      }
      canvas.translate(step / side, 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Stars old) =>
      preview != old.preview || value != old.value || rtl != old.rtl || count != old.count || skin != old.skin;
}
