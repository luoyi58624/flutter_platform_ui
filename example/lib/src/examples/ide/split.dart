part of 'index.dart';

/// 面板共用同一条边，不留间隙。透明的 Div 只在这条边两侧各接管 2px 的指针事件。
class _SplitArea extends StatefulWidget {
  const _SplitArea({required this.left, required this.right, required this.bottom, required this.center});

  /// 工作区不足以并排放下工具窗和预览时，二者轮流占据上排。
  static const singleWidth = 376.0;

  final Widget? left, right, bottom;
  final Widget center;

  @override
  State<_SplitArea> createState() => _SplitAreaState();
}

class _SplitAreaState extends State<_SplitArea> {
  static const _hit = 4.0;

  // 只保存手动调整的首选值。窗口收窄时的临时限幅不写回，重新展开仍按原尺寸布局。
  final _preferred = <_Dock, double>{};

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth, height = box.maxHeight;
      final left = widget.left, right = widget.right, bottom = widget.bottom;

      // 手机宽度下，侧栏替代上排预览；工具栏仍可随时切回。
      final single = width < _SplitArea.singleWidth ? left ?? right : null;
      final leftMin = left == null ? 0.0 : 152.0;
      final rightMin = right == null ? 0.0 : 164.0;
      final reserved = math.min(248.0, width * .43);
      final budget = math.max(leftMin + rightMin, width - reserved);
      final rightWidth = right == null
          ? 0.0
          : (_preferred[_Dock.right] ?? width * .33).clamp(rightMin, budget - leftMin);
      final leftWidth = left == null
          ? 0.0
          : (_preferred[_Dock.left] ?? width * .25).clamp(leftMin, budget - rightWidth);
      final bottomMin = math.min(106.0, height * .4);
      final bottomMax = math.max(bottomMin, height - math.min(144.0, height * .4));
      final bottomHeight = bottom == null
          ? 0.0
          : (_preferred[_Dock.bottom] ?? height * .375).clamp(bottomMin, bottomMax);

      Widget grip(_Dock dock, double extent, double min, double max) => _Grip(
        dock: dock,
        extent: extent,
        min: min,
        max: math.max(min, max),
        onChanged: (size) {
          final value = size?.clamp(min, math.max(min, max)).toDouble();
          if (value == _preferred[dock]) return;
          setState(() {
            if (value == null) {
              _preferred.remove(dock);
            } else {
              _preferred[dock] = value;
            }
          });
        },
      );

      // 拖动只更新定位参数，复用各面板子树；热区宽度不参与任何面板尺寸计算。
      if (height < 158 && bottom != null) return bottom;
      final verticalEnd = bottomHeight + (bottom == null ? 0 : _hit / 2);
      return Div(
        style: const .new(borderRadius: .all(.circular(8)), clipBehavior: .hardEdge),
        child: Stack(
          children: [
            if (single != null)
              Positioned.fill(bottom: bottomHeight, child: single)
            else ...[
              Positioned.fill(
                key: const ValueKey('ide-center'),
                left: leftWidth,
                right: rightWidth,
                bottom: bottomHeight,
                child: widget.center,
              ),
              if (left != null)
                Positioned(
                  key: const ValueKey('ide-left'),
                  left: 0,
                  top: 0,
                  bottom: bottomHeight,
                  width: leftWidth,
                  child: left,
                ),
              if (right != null)
                Positioned(
                  key: const ValueKey('ide-right'),
                  right: 0,
                  top: 0,
                  bottom: bottomHeight,
                  width: rightWidth,
                  child: right,
                ),
            ],
            if (bottom != null)
              Positioned(
                key: const ValueKey('ide-bottom'),
                left: 0,
                right: 0,
                bottom: 0,
                height: bottomHeight,
                child: bottom,
              ),
            // 先命中透明手柄。两个 T 形交点都归横向热区，不与竖向热区重叠。
            if (single == null && left != null)
              Positioned(
                key: const ValueKey(_Dock.left),
                left: leftWidth - _hit / 2,
                top: 0,
                bottom: verticalEnd,
                width: _hit,
                child: grip(.left, leftWidth, leftMin, budget - rightWidth),
              ),
            if (single == null && right != null)
              Positioned(
                key: const ValueKey(_Dock.right),
                right: rightWidth - _hit / 2,
                top: 0,
                bottom: verticalEnd,
                width: _hit,
                child: grip(.right, rightWidth, rightMin, budget - leftWidth),
              ),
            if (bottom != null)
              Positioned(
                key: const ValueKey(_Dock.bottom),
                bottom: bottomHeight - _hit / 2,
                left: 0,
                right: 0,
                height: _hit,
                child: grip(.bottom, bottomHeight, bottomMin, bottomMax),
              ),
          ],
        ),
      );
    },
  );
}

class _Grip extends StatefulWidget {
  const _Grip({
    required this.dock,
    required this.extent,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final _Dock dock;
  final double extent, min, max;
  final ValueChanged<double?> onChanged;

  @override
  State<_Grip> createState() => _GripState();
}

class _GripState extends State<_Grip> {
  Offset _down = .zero;
  double _start = 0;
  bool _dragging = false;

  /// 以按下时的全局位置为参照，指针越过边界再返回时手柄不会跳动。
  void _move(Offset position) {
    final delta = position - _down;
    final change = switch (widget.dock) {
      .left => delta.dx,
      .right => -delta.dx,
      .bottom => -delta.dy,
    };
    widget.onChanged(_start + change);
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.dock == .bottom;
    final name = switch (widget.dock) {
      .left => '左侧宽度',
      .right => '右侧宽度',
      .bottom => '底部高度',
    };
    return Div(
      key: ValueKey('ide-grip-${widget.dock.name}'),
      // 锁定鼠标后不再收到普通悬停事件，激活色跟随拖动生命周期，而不是 hover 或 tap。
      style: .new(
        cursor: horizontal ? SystemMouseCursors.resizeUpDown : SystemMouseCursors.resizeLeftRight,
        bgColor: _dragging ? _Ui.blue : null,
      ),
      semantics: .new(
        properties: .new(
          label: '调整$name',
          value: '${widget.extent.round()}',
          increasedValue: '${(widget.extent + 8).clamp(widget.min, widget.max).round()}',
          decreasedValue: '${(widget.extent - 8).clamp(widget.min, widget.max).round()}',
          onIncrease: () => widget.onChanged(widget.extent + 8),
          onDecrease: () => widget.onChanged(widget.extent - 8),
        ),
      ),
      event: .new(
        behavior: .opaque,
        config: const .new(dragStartDistance: 1),
        // 第一次移动就可能越出 4px 热区。按下即锁，指针路线结束或卸载时由事件内核释放。
        onPointerDown: (e) => e.lockMouseDrag(),
        onDoubleTap: (_) => widget.onChanged(null),
        onDragDown: (e) {
          _start = widget.extent;
          _down = e.globalPosition;
        },
        onDragStart: (e) {
          setState(() => _dragging = true);
          _move(e.globalPosition);
        },
        onDragUpdate: (e) => _move(e.globalPosition),
        onDragEnd: (_) => setState(() => _dragging = false),
        onDragCancel: (_) {
          setState(() => _dragging = false);
          widget.onChanged(_start);
        },
      ),
    );
  }
}
