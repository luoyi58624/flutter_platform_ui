part of 'table.dart';

/// 序号列按挂载处的文字环境测量和绘制，不能只根据位数估算比例字体。
typedef _IndexText = ({TextStyle style, TextScaler scaler, TextDirection direction, Locale? locale});

/// 每个表格单元格只绘制一个绝对序号，测量同一列的可用宽度是控制器的职责。
class const _OrdinalGutter(final int number, final double width, final _IndexText text, final TextAlign align)
    extends LeafRenderObjectWidget {
  /// 测量真实范围内最宽的序号，同时至少为一个数字留位。空表按首号计算。
  static double measureWidth(_IndexText text, int first, int count) {
    final last = count == 0 ? first : first + (count - 1);
    final painter = TextPainter(
      textDirection: text.direction,
      textScaler: text.scaler,
      locale: text.locale,
      maxLines: 1,
    );
    double width(String label) {
      painter.setText(TextSpan(text: label, style: text.style));
      painter.layout();
      return painter.width;
    }

    try {
      var widest = '0';
      var result = width(widest);
      for (var digit = 1; digit <= 9; digit++) {
        final current = width('$digit');
        if (current > result) {
          result = current;
          widest = '$digit';
        }
      }
      final labels = <String>{
        if (last >= 0) ..._rangeWidthCandidates(math.max(0, first), last, widest),
        if (first < 0)
          for (final label in _rangeWidthCandidates(math.max(1, -last), -first, widest)) '-$label',
      };
      for (final label in labels) {
        result = math.max(result, width(label));
      }
      return result;
    } finally {
      painter.dispose();
    }
  }

  // 固定前缀处脱离上下界后，剩余位置取最宽数字；候选数量只随位数增长。
  static Iterable<String> _rangeWidthCandidates(int first, int last, String widestDigit) sync* {
    yield '$first';
    yield '$last';
    bool inRange(String label) {
      if (label.length > 1 && label.startsWith('0')) return false;
      final number = int.tryParse(label);
      return number != null && number >= first && number <= last;
    }

    for (var length = '$first'.length; length <= '$last'.length; length++) {
      for (var leading = 1; leading <= 9; leading++) {
        final repeated = '$leading${widestDigit * (length - 1)}';
        if (inRange(repeated)) yield repeated;
      }
      for (final bound in ['$first', '$last']) {
        if (bound.length != length) continue;
        for (var index = 0; index < length; index++) {
          for (var digit = 0; digit <= 9; digit++) {
            final label = '${bound.substring(0, index)}$digit${widestDigit * (length - index - 1)}';
            if (inRange(label)) yield label;
          }
        }
      }
    }
  }

  @override
  _RenderOrdinalGutter createRenderObject(BuildContext context) => .new(this);

  @override
  void updateRenderObject(BuildContext context, _RenderOrdinalGutter renderObject) => renderObject.update(this);
}

/// 不参与选择和命中。复用行内排版器，整列测宽结果和单行排版分开失效。
class _RenderOrdinalGutter(this._cell) extends RenderBox with RelayoutWhenSystemFontsChangeMixin {
  _OrdinalGutter _cell;
  final _painter = TextPainter(maxLines: 1);

  void update(_OrdinalGutter cell) {
    final old = _cell;
    _cell = cell;
    if (cell.width != old.width) {
      markNeedsLayout();
    } else if (cell.number != old.number || cell.text != old.text || cell.align != old.align) {
      markNeedsPaint();
    }
  }

  @override
  void systemFontsDidChange() {
    _painter.markNeedsLayout();
    super.systemFontsDidChange();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    .new(_cell.width, constraints.hasBoundedHeight ? constraints.maxHeight : constraints.minHeight),
  );

  @override
  void performLayout() => size = computeDryLayout(constraints);

  @override
  double computeMinIntrinsicWidth(double height) => _cell.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _cell.width;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final text = _cell.text;
    final width = math.min(size.width, _cell.width);
    _painter
      ..setText(TextSpan(text: '${_cell.number}', style: text.style))
      ..textAlign = _cell.align
      ..textDirection = text.direction
      ..textScaler = text.scaler
      ..locale = text.locale
      ..layout(minWidth: width, maxWidth: width);
    final canvas = context.canvas;
    canvas.save();
    canvas.clipRect(offset & size);
    _painter.paint(canvas, offset + Offset((size.width - width) / 2, (size.height - _painter.height) / 2));
    canvas.restore();
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }
}
