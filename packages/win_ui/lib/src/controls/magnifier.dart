import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

/// 跟随指针的局部放大镜，覆盖在 [child] 上，不创建第二棵内容树。
///
/// 只对已绘制到当前 Flutter 视图的像素取样，浮层不参与命中、焦点或读屏。
/// 关闭 [enabled] 后仍可单独启用 [highlightPointer]。宿主尺寸由原内容决定。
class const WinMagnifier({
  super.key,
  required final Widget child,
  final bool enabled = true,
  final bool highlightPointer = false,
  final double magnification = 2,
  final Size lensSize = const Size(260, 136),
  final Color highlightColor = const Color(0xffffbd00),
}) extends StatefulWidget {
  this : assert(magnification >= 1 && magnification < double.infinity);

  @override
  State<WinMagnifier> createState() => _MagnifierState();
}

class _MagnifierState extends State<WinMagnifier> {
  final _point = ValueNotifier<Offset?>(null);
  bool get active => widget.enabled || widget.highlightPointer;
  void _move(PointerEvent event) => _point.value = event.localPosition;
  void _leave(PointerEvent event) => _point.value = null;
  void _up(PointerEvent event) {
    if (event.kind != PointerDeviceKind.mouse && event.kind != PointerDeviceKind.trackpad) _leave(event);
  }

  @override
  void didUpdateWidget(WinMagnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!active) _point.value = null;
  }

  @override
  void dispose() {
    _point.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onEnter: active ? _move : null,
    onExit: active ? _leave : null,
    onHover: active ? _move : null,
    child: Listener(
      onPointerDown: active ? _move : null,
      onPointerMove: active ? _move : null,
      onPointerUp: active ? _up : null,
      onPointerCancel: active ? _leave : null,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (active)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: LayoutBuilder(
                    builder: (context, box) => ValueListenableBuilder(
                      valueListenable: _point,
                      builder: (context, p, _) => _overlay(box.biggest, p),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// 在窗口边缘钳制镜框，同时平移采样中心，使鼠标热点下放大后的像素仍落在该热点。
  Widget _overlay(Size area, Offset? point) {
    if (point == null || !area.contains(point) || area.shortestSide < 8 || widget.lensSize.isEmpty) {
      return const SizedBox.shrink();
    }
    final size = Size(
      math.min(area.width - 4, widget.lensSize.width),
      math.min(area.height - 4, widget.lensSize.height),
    );
    final dx = size.width / 2, dy = size.height / 2;
    final center = Offset(point.dx.clamp(dx + 2, area.width - dx - 2), point.dy.clamp(dy + 2, area.height - dy - 2));
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        if (widget.enabled)
          Positioned.fromRect(
            rect: Rect.fromCenter(center: center, width: size.width, height: size.height),
            child: RawMagnifier(
              magnificationScale: widget.magnification,
              focalPointOffset: (point - center) * (1 - 1 / widget.magnification),
              size: size,
              clipBehavior: Clip.hardEdge,
              decoration: const MagnifierDecoration(
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: Color(0xff5d5d5d), width: 2),
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                shadows: [BoxShadow(color: Color(0x5c000000), blurRadius: 6, offset: Offset(0, 2))],
              ),
            ),
          ),
        if (widget.highlightPointer)
          Positioned.fromRect(
            rect: Rect.fromCircle(center: point, radius: 17),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.highlightColor.withValues(alpha: .18),
                shape: BoxShape.circle,
                border: Border.all(color: widget.highlightColor, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
