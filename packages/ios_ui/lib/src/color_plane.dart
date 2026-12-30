part of 'color_picker.dart';

/// 渐变轨道与滑钮使用相同的物理方向。RGB 的两个端点保留其余通道。
class _ChannelRamp extends CustomPainter {
  const _ChannelRamp(this.colors, this.rtl);
  final List<Color> colors;
  final bool rtl;
  static const hues = <Color>[
    .new(0xffff0000),
    .new(0xffffff00),
    .new(0xff00ff00),
    .new(0xff00ffff),
    .new(0xff0000ff),
    .new(0xffff00ff),
    .new(0xffff0000),
  ];

  /// 在当前裁剪区域内衬一层棋盘格，让透明色和白色可以区分。
  static void paintChecks(Canvas canvas, Rect rect) {
    final paint = Paint()
      ..isAntiAlias = false
      ..color = const .new(0xffffffff);
    canvas.drawRect(rect, paint);
    paint.color = const .new(0xffc8c8ce);
    const step = 4.0;
    for (var y = 0; y * step < rect.height; y++) {
      for (var x = y % 2; x * step < rect.width; x += 2) {
        canvas.drawRect(.fromLTWH(rect.left + x * step, rect.top + y * step, step, step), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final bounds = RRect.fromRectAndRadius(rect, .circular(size.height / 2));
    final left = rect.centerLeft, right = rect.centerRight;
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        rtl ? right : left,
        rtl ? left : right,
        colors,
        colors.length == 2 ? null : const [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6, 1],
      );
    if (colors.first.a < 1) {
      canvas.save();
      canvas.clipRRect(bounds);
      paintChecks(canvas, rect);
      canvas.drawRect(rect, paint);
      canvas.restore();
    } else {
      canvas.drawRRect(bounds, paint);
    }
  }

  @override
  bool shouldRepaint(_ChannelRamp old) => rtl != old.rtl || !listEquals(colors, old.colors);
}

/// 同一块二维命中面接收整笔滑选。只在松手更新颜色，预览时仅重绘游标，不重建表单。
class _ColorPlane extends StatefulWidget {
  const _ColorPlane({
    super.key,
    required this.grid,
    required this.disabled,
    required this.focusNode,
    required this.label,
    required this.color,
    required this.hsv,
    required this.onColor,
    required this.onHsv,
  });
  final bool grid, disabled;
  final FocusNode? focusNode;
  final String label;
  final Color color;
  final HSVColor hsv;
  final ValueChanged<Color> onColor;
  final ValueChanged<HSVColor> onHsv;

  @override
  State<_ColorPlane> createState() => _PlaneState();
}

class _PlaneState extends State<_ColorPlane> {
  final _area = GlobalKey();
  final _cursor = ValueNotifier<Offset?>(null);

  /// 使用原始二维坐标而不是投影后的命中点。光谱可拖到边缘，预设色块允许移出取消。
  Offset? _point(Offset? global) {
    if (global == null || widget.disabled) return null;
    final box = _area.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return null;
    final local = box.globalToLocal(global);
    if (widget.grid && !box.size.contains(local)) return null;
    return .new((local.dx / box.size.width).clamp(0, 1), (local.dy / box.size.height).clamp(0, 1));
  }

  void _apply(Offset? point) {
    if (point == null || widget.disabled) return;
    if (widget.grid) {
      widget.onColor(_Swatches.at(point).withValues(alpha: widget.color.a));
    } else {
      widget.onHsv(widget.hsv.withSaturation(point.dx).withValue(1 - point.dy));
    }
  }

  void _adjust(int dx, int dy) {
    if (widget.disabled) return;
    if (widget.grid) {
      final index = _Swatches.index(widget.color);
      final delta = dx + dy * _Swatches.cols;
      final last = _Swatches.colors.length - 1;
      final next = index < 0 ? (delta < 0 ? last : 0) : (index + delta).clamp(0, last);
      _apply(_Swatches.center(next));
    } else {
      _apply(.new((widget.hsv.saturation + dx * .02).clamp(0, 1), (1 - widget.hsv.value + dy * .02).clamp(0, 1)));
    }
  }

  void _key(KeyEventDetails event) {
    if (widget.disabled || event.defaultPrevented) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _adjust(-1, 0);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _adjust(1, 0);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _adjust(0, -1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _adjust(0, 1);
    } else {
      return;
    }
    event.preventDefault();
  }

  @override
  void didUpdateWidget(_ColorPlane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disabled) _cursor.value = null;
  }

  @override
  void dispose() {
    _cursor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    return TouchActionScope(
      followAxis: .horizontal,
      allowMouseDrag: true,
      onPositionChanged: (point) => _cursor.value = _point(point),
      child: TouchAction(
        enabled: !widget.disabled,
        child: Div(
          key: _area,
          focusNode: widget.focusNode,
          disabled: widget.disabled,
          semantics: .new(
            container: true,
            exclude: true,
            properties: .new(
              slider: true,
              label: widget.label,
              enabled: !widget.disabled,
              value: '#${CupertinoColorPicker.hex(widget.color)}',
              onIncrease: widget.disabled ? null : () => _adjust(1, 0),
              onDecrease: widget.disabled ? null : () => _adjust(-1, 0),
            ),
          ),
          event: .new(
            behavior: .opaque,
            onTap: widget.disabled ? null : (e) => _apply(_point(e.globalPosition)),
            onKeyDown: _key,
            onKeyRepeat: _key,
          ),
          style: .new(
            width: '100%',
            aspectRatio: 1.55,
            borderRadius: .circular(CupertinoComponents.of(context).version == .ios26 ? 16 : 9),
            clipBehavior: .antiAlias,
            cursor: widget.disabled ? SystemMouseCursors.basic : SystemMouseCursors.precise,
            onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineColor: vars.primary)),
            onDisabled: const .new(opacity: .5),
          ),
          child: Stack(
            fit: .expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: _Palette(widget.grid, widget.hsv.hue))),
              CustomPaint(painter: _ColorCursor(_cursor, widget.grid, widget.color, widget.hsv)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 同一份色表负责绘制、指针拾色和键盘定位，避免因亮度取整而选错相邻色块。
abstract final class _Swatches {
  static const cols = 10, rows = 8;
  static final colors = <Color>[
    for (var i = 0; i < cols; i++) HSLColor.fromAHSL(1, 0, 0, 1 - i / (cols - 1)).toColor(),
    for (var row = 1; row < rows; row++)
      for (var col = 0; col < cols; col++) HSLColor.fromAHSL(1, col * 360 / cols, .88, .92 - (row - 1) * .12).toColor(),
  ];
  static int index(Color color) => colors.indexWhere((v) => v.toARGB32() == (color.toARGB32() | 0xff000000));
  static int cell(Offset point) =>
      (point.dy * rows).floor().clamp(0, rows - 1) * cols + (point.dx * cols).floor().clamp(0, cols - 1);
  static Color at(Offset point) => colors[cell(point)];
  static Offset center(int cell) => .new((cell % cols + .5) / cols, (cell ~/ cols + .5) / rows);
}

class _Palette extends CustomPainter {
  const _Palette(this.grid, this.hue);
  final bool grid;
  final double hue;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    if (grid) {
      final w = size.width / _Swatches.cols;
      final h = size.height / _Swatches.rows;
      paint.isAntiAlias = false;
      for (final (i, color) in _Swatches.colors.indexed) {
        canvas.drawRect(.fromLTWH(i % _Swatches.cols * w, i ~/ _Swatches.cols * h, w, h), paint..color = color);
      }
      return;
    }
    final bounds = Offset.zero & size;
    final hueColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    paint.shader = ui.Gradient.linear(.zero, .new(size.width, 0), [const .new(0xffffffff), hueColor]);
    canvas.drawRect(bounds, paint);
    paint.shader = ui.Gradient.linear(.zero, .new(0, size.height), const [.new(0x00000000), .new(0xff000000)]);
    canvas.drawRect(bounds, paint);
  }

  @override
  bool shouldRepaint(_Palette old) => old.grid != grid || (!grid && old.hue != hue);
}

class _ColorCursor extends CustomPainter {
  _ColorCursor(this.cursor, this.grid, this.color, this.hsv) : super(repaint: cursor);
  final ValueNotifier<Offset?> cursor;
  final bool grid;
  final Color color;
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final point = cursor.value;
    Offset at;
    Color tint;
    if (grid) {
      final cell = point == null ? _Swatches.index(color) : _Swatches.cell(point);
      if (cell < 0) return;
      at = _Swatches.center(cell);
      tint = _Swatches.colors[cell];
    } else {
      at = point ?? .new(hsv.saturation, 1 - hsv.value);
      tint = hsv.withSaturation(at.dx).withValue(1 - at.dy).toColor();
    }
    final radius = math.min(size.shortestSide / 3, point == null ? 8.0 : 14.0);
    final center = Offset(
      (size.width * at.dx).clamp(radius, size.width - radius),
      (size.height * at.dy).clamp(radius, size.height - radius),
    );
    final paint = Paint()..color = const .new(0x66000000);
    canvas.drawCircle(center, radius + 1, paint);
    canvas.drawCircle(center, radius, paint..color = const .new(0xffffffff));
    canvas.drawCircle(center, math.max(0, radius - 2.5), paint..color = tint.withValues(alpha: 1));
  }

  @override
  bool shouldRepaint(_ColorCursor old) =>
      old.color != color || old.grid != grid || old.hsv != hsv || old.cursor != cursor;
}
