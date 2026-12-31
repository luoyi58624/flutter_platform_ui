import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Positioned, Stack;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 两栏区域的像素分隔条。[extent] 始终指 [pane] 的尺寸，收窄宿主不会篡改首选尺寸。
/// 按方向键微调，按住 Shift 加速，双击在第二次按下时回到 [resetExtent]。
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
    final line = ControlSkin.of(context).lineExtent(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = horizontal ? box.maxWidth : box.maxHeight;
        final gapSize = math.min(line, size);
        // 拖动上限沿用一个逻辑单位的保留量；跨显示器时不能改变用户的首选宽度。
        final max = math.max(0.0, size - minimumRemaining - math.max(1.0, gapSize));
        final min = math.min(max, minimum);
        final width = extent.clamp(min, max);
        // 分隔线只占一个物理像素，拖动热区仍为 5 个逻辑像素并以线为中心。
        final edge = (trailing ? size - width - gapSize : width) - (5 - gapSize) / 2;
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
        final gap = SizedBox(width: horizontal ? gapSize : null, height: horizontal ? null : gapSize);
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
              Positioned(left: edge, top: 0, bottom: 0, width: 5, child: handle)
            else
              Positioned(top: edge, left: 0, right: 0, height: 5, child: handle),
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
  PointerUpEvent? _lastTap;
  Offset _origin = .zero;
  double _initial = 0;
  bool get horizontal => widget.axis == .horizontal;
  double _axis(Offset point) => horizontal ? point.dx : point.dy;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final line = skin.lineExtent(context);
    final min = widget.minimum, max = widget.maximum;
    final width = widget.extent.clamp(min, max);
    final sign = widget.trailing ? -1 : 1;
    void change(double value) => widget.onChanged(value.clamp(min, max));
    return SizedBox(
      width: horizontal ? 5 : double.infinity,
      height: horizontal ? double.infinity : 5,
      child: Div(
        semantics: .new(
          properties: .new(
            label: widget.label,
            value: '${width.round()} 像素',
            increasedValue: '${(width + 5).clamp(min, max).round()} 像素',
            decreasedValue: '${(width - 5).clamp(min, max).round()} 像素',
            onIncrease: () => change(width + 5),
            onDecrease: () => change(width - 5),
          ),
        ),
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
          child: Div(
            style: .new(cursor: horizontal ? SystemMouseCursors.resizeLeftRight : SystemMouseCursors.resizeUpDown),
            event: .new(
              behavior: .opaque,
              onPointerEnter: (_) => setState(() => _hover = true),
              onPointerExit: (_) => setState(() => _hover = false),
              onPointerDown: (details) {
                final e = details.pointerEvent;
                if (_pointer != null) return;
                final last = _lastTap;
                _lastTap = null;
                if (e.buttons != kPrimaryButton) return;
                final reset = widget.resetExtent;
                if (reset != null &&
                    last != null &&
                    last.kind == e.kind &&
                    (e.position - last.position).distanceSquared < 25 &&
                    e.timeStamp - last.timeStamp < const .new(milliseconds: 420)) {
                  // 复位会移动手柄，后续移动或取消不能再写回原尺寸。
                  change(reset);
                  return;
                }
                // 手柄只有 5 像素，第一次 Move 就可能越过它。双击复位不进入拖动。
                if (!details.eagerGesture()) return;
                details.lockMouseDrag();
                _origin = e.position;
                _initial = width;
                setState(() => _pointer = e.pointer);
              },
              onPointerMove: (e) {
                if (e.pointer == _pointer) change(_initial + sign * _axis(e.globalPosition - _origin));
              },
              onPointerUp: (details) {
                final e = details.pointerEvent as PointerUpEvent;
                if (e.pointer != _pointer) return;
                if (widget.resetExtent != null && (e.position - _origin).distanceSquared < 9) _lastTap = e;
                setState(() => _pointer = null);
              },
              onPointerCancel: (e) {
                if (e.pointer != _pointer) return;
                setState(() => _pointer = null);
                change(_initial);
              },
            ),
            child: Center(
              child: SizedBox(
                width: horizontal ? line : double.infinity,
                height: horizontal ? double.infinity : line,
                child: Div(
                  style: .new(
                    options: skin.lines,
                    bgColor: _focus || _pointer != null
                        ? skin.accent
                        : _hover
                        ? skin.edge
                        : .new(skin.dark ? 0xff454545 : 0xffe1e1e1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
