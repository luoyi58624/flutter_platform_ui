part of 'slider.dart';

/// 轨道、刻度和端点共用逻辑坐标。动画只改变显示值，不回写模型。
extension _SliderLayout on SliderState {
  bool get _vertical => widget.orientation == Axis.vertical;
  bool get _reversed => _vertical || _rtl;
  double _axisPoint(Offset point) => _vertical ? point.dy : point.dx;
  double _physical(double logical) => _reversed ? _width - logical : logical;
  double get _inset => math.min(_width, math.max(_skin.thumbSize, _skin.trackHeight)) / 2;
  double get _extent => _width - _inset * 2;

  /// 将数值投影到轨道，端点中心始终保留半个滑块的空间。
  double _position(double amount) {
    final span = widget.max - widget.min;
    if (span == 0 || !span.isFinite) return _inset;
    return _inset + (amount.clamp(widget.min, widget.max) - widget.min) / span * _extent;
  }

  void _startMotion() {
    _from = Offset(_displayValues.first, _displayValues.last);
    _motion.duration = _skin.settleDuration;
    _motion.forward(from: 0);
  }

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final styleContext = Div.of(context);
    _tapping = styleContext.hasTap;
    _focusVisible = styleContext.hasFocusVisible;
    if (!styleContext.hasHover) _hoverAxis = null;

    final single = !widget.isRange;
    final main = _vertical ? constraints.maxHeight : constraints.maxWidth;
    final length = main.isFinite ? main : 144.0;
    final thickness = math.max(_skin.minHeight, math.max(_skin.trackHeight, _skin.thumbSize));
    final size = constraints.constrain(_vertical ? Size(thickness, length) : Size(length, thickness));
    _width = _vertical ? size.height : size.width;
    final cross = _vertical ? size.width : size.height;
    final preview = previewValues;
    final target = _rawValues ?? preview;
    final end = Offset(target.first, target.last);
    // 触屏起拖只启动一次过渡，随后只替换终点，进度到 1 后直接跟随指针。
    final direct = _rawValues != null && !_touchDrag;
    if (direct || _skin.settleDuration == Duration.zero || _displayValues.length != target.length) {
      if (!_motion.isCompleted) _motion.value = 1;
    } else if (end != _target && !_touchDrag) {
      _startMotion();
    }
    _target = end;
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final display = Offset.lerp(_from, end, _skin.settleCurve.transform(_motion.value))!;
        _displayValues = single ? [display.dx] : ([display.dx, display.dy]..sort());
        final start = single ? widget.min : _displayValues.first;
        final stop = _displayValues.last;
        return SizedBox(
          key: _control,
          width: size.width,
          height: size.height,
          child: Stack(
            alignment: .topLeft,
            clipBehavior: Clip.none,
            children: [
              // 原生凹槽可以画在整个交互面上；没有任何轨道内容时无需空 Stack 和旋转层。
              if (_skin.rail != null || _skin.fill != null || (_skin.buffer != null && widget.buffer != null))
                _buildRail(start, stop),
              for (final mark in marks) ...[
                if (_skin.markBuilder case final build?)
                  _anchor(
                    _position(mark.value),
                    cross / 2,
                    build(context, mark, mark.value >= start && mark.value <= stop),
                  ),
                if (mark.label case final label?) _anchor(_position(mark.value), cross + 10, Div(child: label)),
              ],
              if (!single) _positionThumb(context, 1 - _activeThumb, cross),
              _positionThumb(context, _activeThumb, cross),
              if (_skin.valueLabelBuilder case final build?)
                for (var i = 0; i < preview.length; i++)
                  if (_showValueLabel(i))
                    _anchor(_position(_displayValues[i]), cross / 2, build(context, i, _valueText(i, preview[i]))),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRail(double start, double stop) {
    Widget segment(double a, double b, Widget child) =>
        Positioned(left: _position(a) - _inset, width: _position(b) - _position(a), top: 0, bottom: 0, child: child);
    final buffer = widget.buffer;
    final rail = SizedBox(
      height: _skin.trackHeight,
      width: _extent,
      child: Stack(
        alignment: .topLeft,
        children: [
          if (_skin.rail case final rail?) Positioned.fill(child: rail),
          if (_skin.buffer != null && buffer != null && buffer.isFinite)
            segment(widget.min, math.max(buffer, stop), _skin.buffer!),
          if (_skin.fill case final fill?) segment(start, stop, fill),
        ],
      ),
    );
    return Positioned.fill(
      child: Div(
        style: .new(
          pointerEvents: .ignore,
          alignment: .center,
          transform: !_vertical && _rtl ? const .scaleX(-1) : null,
        ),
        child: _vertical ? RotatedBox(quarterTurns: -1, child: rail) : rail,
      ),
    );
  }

  // 在稳定的数值中心锚定视觉；视觉宽高变化不参与数值映射。
  Widget _anchor(double position, double crossPosition, Widget child) {
    return Positioned(
      left: _vertical ? crossPosition : _physical(position),
      top: _vertical ? _physical(position) : crossPosition,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: Div(
          style: const .new(pointerEvents: .ignore),
          child: child,
        ),
      ),
    );
  }

  Widget _positionThumb(BuildContext context, int index, double cross) {
    final center = _physical(_position(_displayValues[index]));
    final size = _skin.thumbSize;
    Widget child = _skin.thumbBuilder?.call(context, index) ?? const SizedBox.expand();
    if (widget.isRange) {
      child = Div(
        semantics: .new(container: true, properties: _semantics(index)),
        child: Focus(
          focusNode: _focusFor(index),
          canRequestFocus: !disabled,
          onFocusChange: (focused) => _onThumbFocus(index, focused),
          onKeyEvent: (_, event) =>
              (event is KeyDownEvent || event is KeyRepeatEvent) && _handleKey(index, event.logicalKey)
              ? KeyEventResult.handled
              : KeyEventResult.ignored,
          child: child,
        ),
      );
    }
    return Positioned(
      key: ValueKey('slider-thumb-$index'),
      left: (_vertical ? cross / 2 : center) - size / 2,
      top: (_vertical ? center : cross / 2) - size / 2,
      width: size,
      height: size,
      child: child,
    );
  }
}
