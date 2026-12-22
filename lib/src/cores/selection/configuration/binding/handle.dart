import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

import '../../../view/event.dart';
import '../../../view/style.dart';

import '../../../view/index.dart';
import '../index.dart' show ElSelectionHandle;

/// 一次句柄拖动的抓取偏移，两种文本宿主共用同一坐标换算。
final class SelectionHandleDrag {
  /// 按下时记录原始手指位置与端点所在行的中心。
  SelectionHandleDrag({required Offset pointer, required Offset anchor}) : _grab = pointer - anchor;

  final Offset _grab;

  /// 把原始手指位置换算成选区引擎查询的文字位置。
  Offset positionFor(Offset pointer) => pointer - _grab;

  /// 从文字查询位置还原手指位置，供放大镜跟随。
  Offset pointerFor(Offset position) => position + _grab;
}

/// 共用句柄热区与拖动行为，端点跟随由外层定位宿主处理。
class SelectionHandle extends StatefulWidget {
  /// 回调接收原始全局手指位置，文字偏移通过 SelectionHandleDrag 换算。
  const SelectionHandle({
    super.key,
    required this.handle,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    this.onDragCancel,
    this.onPressed,
    this.acceptsPointer,
  });

  /// 句柄视觉、本地尺寸、锚点与热区。
  final ElSelectionHandle handle;

  /// 超过六像素后通知开始，位置仍为最初按下点。
  final ValueChanged<Offset> onDragStart;

  /// 当前原始手指位置。
  final ValueChanged<Offset> onDragUpdate;

  /// 正常拖动结束；未提供独立取消回调时也作为取消兜底。
  final VoidCallback onDragEnd;

  /// 系统取消时结束拖动并保留最后有效位置。
  final VoidCallback? onDragCancel;

  /// 未形成拖动时的点击动作，例如光标水滴切换工具条。
  final VoidCallback? onPressed;

  /// 允许操作句柄的设备，省略时接受全部设备。
  final bool Function(PointerDeviceKind)? acceptsPointer;

  @override
  State<SelectionHandle> createState() => _SelectionHandleState();
}

class _SelectionHandleState extends State<SelectionHandle> {
  Offset? _down;
  bool _dragging = false;

  bool _accepts(ElEventDetails event) {
    final kind = event.pointerEvent?.kind;
    return kind != null && (widget.acceptsPointer?.call(kind) ?? true);
  }

  void _finish({bool cancelled = false}) {
    _down = null;
    if (!_dragging) return;
    _dragging = false;
    if (mounted) {
      (cancelled ? widget.onDragCancel ?? widget.onDragEnd : widget.onDragEnd)();
    }
  }

  @override
  void dispose() {
    // ElView 卸载会派发取消；这里只清本地状态，避免再调用可能已释放的宿主。
    _down = null;
    _dragging = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (:child, :size, :anchor, :hitRect) = widget.handle;
    return ElView(
      style: ElStyle(
        width: hitRect.width,
        height: hitRect.height,
        bgColor: const Color(0x00000000),
        pointerEvents: .auto,
      ),
      event: ElEvent(
        config: ElEventConfig(
          dragStartDistance: 6,
          dragDevices: widget.acceptsPointer == null
              ? null
              : {
                  for (final kind in PointerDeviceKind.values)
                    if (widget.acceptsPointer!(kind)) kind,
                },
        ),

        onPointerDown: (event) {
          if (!_accepts(event)) return;
          _down = event.globalPosition;
          // 按下先隔离正文选区，超过拖动阈值后才认领手势。
          event.stopPropagation();
        },
        onPointerUp: (_) => _down = null,
        onPointerCancel: (_) => _finish(cancelled: true),
        onDragStart: (event) {
          if (!_accepts(event)) return;
          // 认领句柄拖动，正文和外层滚动不再响应同一次手势。
          event
            ..eagerGesture(cancelSelfTap: true)
            ..stopPropagation();
          _dragging = true;
          widget.onDragStart(_down ?? event.globalPosition);
          widget.onDragUpdate(event.globalPosition);
        },
        onDragUpdate: (event) {
          if (_dragging) widget.onDragUpdate(event.globalPosition);
        },
        onDragEnd: (_) => _finish(),
        onDragCancel: (_) => _finish(cancelled: true),
        onTap: widget.onPressed == null
            ? null
            : (event) {
                if (_accepts(event)) widget.onPressed!();
              },
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: -hitRect.left, top: -hitRect.top, width: size.width, height: size.height, child: child),
        ],
      ),
    );
  }
}
