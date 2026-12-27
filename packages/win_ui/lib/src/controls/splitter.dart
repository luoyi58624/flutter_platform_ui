import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'skin.dart';

/// 两栏区域的像素分隔条。[extent] 始终指 [pane] 的尺寸，收窄宿主不会篡改首选尺寸。
/// 按方向键微调，按住 Shift 加速，双击时回到 [resetExtent]。
class const WinSplitView({
  super.key,
  required final Widget pane,
  required final Widget child,
  required final double extent,
  required final ValueChanged<double> onChanged,
  final Axis axis = Axis.horizontal,
  final bool trailing = false,
  final double minimum = 100,
  final double minimumRemaining = 140,
  final double? resetExtent,
  final String label = '调整窗格大小',
}) extends StatelessWidget {
  this : assert(minimum >= 0 && minimumRemaining >= 0);

  @override
  Widget build(BuildContext context) {
    final horizontal = axis == .horizontal;
    return LayoutBuilder(
      builder: (context, box) {
        final size = horizontal ? box.maxWidth : box.maxHeight;
        final max = math.max(0.0, size - minimumRemaining - 1);
        final min = math.min(max, minimum);
        final width = extent.clamp(min, max);
        final edge = trailing ? size - width - 1 : width;
        final handle = WinSplitter(
          extent: width,
          minimum: min,
          maximum: max,
          axis: axis,
          trailing: trailing,
          label: label,
          resetExtent: resetExtent,
          onChanged: onChanged,
        );
        final side = SizedBox(width: horizontal ? width : null, height: horizontal ? null : width, child: pane);
        final body = Expanded(child: child);
        final gap = SizedBox(width: horizontal ? 1 : null, height: horizontal ? null : 1);
        return Stack(
          fit: StackFit.expand,
          children: [
            Flex(
              direction: axis,
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: trailing ? [body, gap, side] : [side, gap, body],
            ),
            if (horizontal)
              Positioned(left: edge - 2, top: 0, bottom: 0, width: 5, child: handle)
            else
              Positioned(top: edge - 2, left: 0, right: 0, height: 5, child: handle),
          ],
        );
      },
    );
  }
}

/// 可单独放在滚动列表中两组内容之间的调整手柄。拖动轴由 [axis] 指定；
/// [trailing] 表示受控区域在手柄右侧或下方。组件只报告尺寸，不替调用方修改布局。
/// 交互宽度为 5 像素，支持键盘微调、双击复位、取消拖动与辅助功能增减。
class const WinSplitter({
  super.key,
  required final double extent,
  required final ValueChanged<double> onChanged,
  final Axis axis = Axis.horizontal,
  final bool trailing = false,
  final double minimum = 0,
  final double maximum = double.infinity,
  final double? resetExtent,
  final String label = '调整窗格大小',
}) extends StatefulWidget {
  this
    : assert(minimum >= 0 && minimum < double.infinity && maximum >= minimum),
      assert(extent > double.negativeInfinity && extent < double.infinity);
  @override
  State<WinSplitter> createState() => _SplitState();
}

class _SplitState extends State<WinSplitter> {
  bool _hover = false, _focus = false;
  int? _pointer;
  Duration? _last;
  Offset _origin = Offset.zero, _lastPoint = Offset.zero;
  double _initial = 0;
  bool get horizontal => widget.axis == .horizontal;
  double _axis(Offset point) => horizontal ? point.dx : point.dy;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final min = widget.minimum, max = widget.maximum;
    final width = widget.extent.clamp(min, max);
    final sign = widget.trailing ? -1 : 1;
    void change(double value) => widget.onChanged(value.clamp(min, max));
    return SizedBox(
      width: horizontal ? 5 : double.infinity,
      height: horizontal ? double.infinity : 5,
      child: Semantics(
        label: widget.label,
        value: '${width.round()} 像素',
        increasedValue: '${(width + 5).clamp(min, max).round()} 像素',
        decreasedValue: '${(width - 5).clamp(min, max).round()} 像素',
        onIncrease: () => change(width + 5),
        onDecrease: () => change(width - 5),
        child: Focus(
          onFocusChange: (v) => setState(() => _focus = v),
          onKeyEvent: (_, e) {
            if (e is KeyUpEvent) return .ignored;
            final key = e.logicalKey;
            final step = HardwareKeyboard.instance.isShiftPressed ? 20.0 : 4.0;
            if (key == (horizontal ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowUp)) {
              change(width - sign * step);
            } else if (key == (horizontal ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowDown)) {
              change(width + sign * step);
            } else {
              return .ignored;
            }
            return .handled;
          },
          child: MouseRegion(
            cursor: horizontal ? SystemMouseCursors.resizeLeftRight : SystemMouseCursors.resizeUpDown,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                if (_pointer != null || e.buttons != kPrimaryButton) return;
                _origin = e.position;
                _initial = width;
                setState(() => _pointer = e.pointer);
              },
              onPointerMove: (e) {
                if (e.pointer == _pointer) change(_initial + sign * _axis(e.position - _origin));
              },
              onPointerUp: (e) {
                if (e.pointer != _pointer) return;
                final tap = (e.position - _origin).distance < 3;
                if (tap &&
                    _last != null &&
                    (e.position - _lastPoint).distance < 5 &&
                    e.timeStamp - _last! < const Duration(milliseconds: 420) &&
                    widget.resetExtent != null) {
                  change(widget.resetExtent!);
                  _last = null;
                } else {
                  _last = tap ? e.timeStamp : null;
                  _lastPoint = e.position;
                }
                setState(() => _pointer = null);
              },
              onPointerCancel: (e) {
                if (e.pointer != _pointer) return;
                _last = null;
                setState(() => _pointer = null);
                change(_initial);
              },
              child: Center(
                child: Container(
                  width: horizontal ? 1 : double.infinity,
                  height: horizontal ? double.infinity : 1,
                  color: _focus || _pointer != null
                      ? skin.accent
                      : _hover
                      ? skin.edge
                      : Color(skin.dark ? 0xff454545 : 0xffe1e1e1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
