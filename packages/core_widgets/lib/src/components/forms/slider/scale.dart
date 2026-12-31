part of 'slider.dart';

/// 数值轴：清洗刻度、按网格吸附，并为键盘和读屏计算下一档。
extension _SliderScale on SliderState {
  /// 方向键和无障碍操作默认前进一档。
  double get _keyStep => widget.step ?? (widget.max - widget.min) / 100;

  // 十进制网格由起点和步长共同决定，同时处理 1e-12 这类表示法。
  int _gridPrecision() {
    int places(double number) {
      final text = number.toString();
      final e = text.indexOf('e');
      final end = e < 0 ? text.length : e;
      final exponent = e < 0 ? 0 : int.parse(text.substring(e + 1));
      final dot = text.indexOf('.');
      return math.max(0, (dot < 0 ? 0 : end - dot - 1) - exponent);
    }

    return math.max(places(widget.min), places(widget.step ?? 0));
  }

  bool get _marksOnly => widget.step == null && widget.marks is List<SliderMark>;

  List<SliderMark> _createMarks() {
    final input = widget.marks;
    if (input is List<SliderMark>) {
      final unique = <double, SliderMark>{};
      for (final mark in input) {
        if (mark.value.isFinite && mark.value >= widget.min && mark.value <= widget.max) {
          unique[mark.value] = mark;
        }
      }
      return unique.values.toList()..sort((a, b) => a.value.compareTo(b.value));
    }
    final step = widget.step;
    if (input != true || step == null || !((widget.max - widget.min) / step).isFinite) {
      return const [];
    }
    final count = ((widget.max - widget.min) / step).floorToDouble();
    final stride = math.max(1.0, (count / 1000).ceilToDouble());
    return [
      for (var i = 0.0; i <= count; i += stride) SliderMark(value: _normalize(widget.min + i * step)),
      if (count == 0
          ? widget.min != widget.max
          : widget.min + (count / stride).floorToDouble() * stride * step < widget.max)
        SliderMark(value: widget.max),
    ];
  }

  /// 已清洗的刻度严格递增。找第一个不小于目标值的位置，末尾也可以是插入点。
  int _markIndex(double amount) {
    var low = 0;
    var high = marks.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (marks[mid].value < amount) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double _normalize(double amount) {
    final clamped = (amount.isFinite ? amount : widget.min).clamp(widget.min, widget.max);
    if (_marksOnly) {
      if (marks.isEmpty) return widget.min;
      final index = _markIndex(clamped);
      if (index == 0) return marks.first.value;
      if (index == marks.length) return marks.last.value;
      final lower = marks[index - 1].value;
      final upper = marks[index].value;
      return clamped - lower < upper - clamped ? lower : upper;
    }
    final step = widget.step;
    if (step == null || clamped == widget.min || clamped == widget.max) {
      return clamped;
    }
    final ticks = (clamped - widget.min) / step;
    if (!ticks.isFinite) return clamped;
    final lower = widget.min + ticks.floorToDouble() * step;
    final upper = math.min(widget.max, lower + step);
    final snapped = (clamped - lower < upper - clamped ? lower : upper).clamp(widget.min, widget.max);
    if (snapped == widget.max || snapped == widget.min || _stepDigits > 20) {
      return snapped;
    }
    return double.parse(snapped.toStringAsFixed(_stepDigits)).clamp(widget.min, widget.max);
  }

  /// 从当前值向前或向后移动一档。末档不足一个步长时仍能回到上一档。
  double _adjacent(double amount, bool increase, {double? pageStep}) {
    if (_marksOnly) {
      var index = _markIndex(amount);
      if (!increase) return index == 0 ? amount : marks[index - 1].value;
      if (index < marks.length && marks[index].value == amount) index++;
      return index < marks.length ? marks[index].value : amount;
    }
    final step = widget.step;
    if (pageStep == null && !increase && step != null && amount == widget.max) {
      final ticks = ((widget.max - widget.min) / step).floorToDouble();
      if (ticks.isFinite) {
        final lastTick = _normalize(widget.min + ticks * step);
        if (lastTick < amount) return lastTick;
      }
    }
    return _normalize(amount + (increase ? 1 : -1) * (pageStep ?? _keyStep));
  }

  /// 计算指定端点可到达的值，供键盘和读屏操作共用。
  double _limit(int index, double next) {
    final amount = _normalize(next);
    if (!widget.isRange || !widget.disableSwap) return amount;
    final other = values[1 - index];
    return index == 0 ? math.min(amount, other) : math.max(amount, other);
  }
}
