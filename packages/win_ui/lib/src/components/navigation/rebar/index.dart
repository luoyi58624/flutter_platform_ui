import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, KeyEventDetails;
import 'package:core_widgets/flutter_widgets.dart';

import '../../layout/draggable/index.dart';
import '../../skin/index.dart';

/// 工具带的一个分区。[value] 是稳定且唯一的标识，[width] 包含拖动手柄在内。
/// [child] 可以是命令栏、地址输入框或其他任意工具，分区换行和重排不会重置其状态。
class const WinRebarBand<T extends Object>({
  required final T value,
  required final String label,
  required final double width,
  required final Widget child,
}) {
  this : assert(width > 0 && width < double.infinity);
}

/// Windows 可拖动工具带。按分区整体换行，每行最后一个分区填满剩余空间。
///
/// [onReorder] 返回被移动的分区值和移动后的目标索引；调用方负责保存新顺序。
/// 不提供该回调时隐藏手柄并锁定布局。手柄支持鼠标拖放、方向键和 Home / End。
class const WinRebar<T extends Object>({
  super.key,
  required final List<WinRebarBand<T>> bands,
  final void Function(T value, int index)? onReorder,
  final double gripHeight = 32,
}) extends StatefulWidget {
  this : assert(gripHeight > 0 && gripHeight < double.infinity);

  @override
  State<WinRebar<T>> createState() => _RebarState<T>();
}

/// 同一桌面可以同时拖动多个窗口里的同名分区，不接受其他工具带发来的标识。
class const _DragBand<T extends Object>(final _RebarState<T> owner, final T value);

class _RebarState<T extends Object> extends State<WinRebar<T>> {
  bool get _movable => widget.onReorder != null && widget.bands.length > 1;

  /// 只计算各分区宽度。换行交给同一棵 Wrap，避免移到另一行时跨父节点搬运或丢失输入焦点。
  List<double> _widths(double width) {
    final result = <double>[];
    var free = width;
    for (final band in widget.bands) {
      final extent = math.min(width, band.width);
      if (free < extent && result.isNotEmpty) {
        result.last += free;
        free = width;
      }
      result.add(extent);
      free -= extent;
    }
    if (free.isFinite && result.isNotEmpty) result.last += free;
    return result;
  }

  void _move(T value, int target) {
    if (!mounted || !_movable) return;
    final current = widget.bands.indexWhere((b) => b.value == value);
    if (current < 0 || current == target || target < 0 || target >= widget.bands.length) return;
    widget.onReorder!(value, target);
  }

  Widget _grip(WinRebarBand<T> band, int index, ControlSkin s, bool rtl) {
    final last = widget.bands.length - 1;
    void key(KeyEventDetails e) {
      final next = switch (e.logicalKey) {
        .home => 0,
        .end => last,
        .arrowUp => index - 1,
        .arrowDown => index + 1,
        .arrowLeft => index + (rtl ? 1 : -1),
        .arrowRight => index + (rtl ? -1 : 1),
        _ => null,
      };
      if (next == null) return;
      e.preventDefault();
      e.stopPropagation();
      _move(band.value, next);
    }

    return WinDraggable<_DragBand<T>>(
      data: _DragBand<T>(this, band.value),
      hitTestBehavior: .opaque,
      feedback: Div(
        style: .new(
          color: s.controlInk,
          bgColor: s.paper,
          fontSize: s.controlFontSize,
          border: .all(borderColor: s.hotEdge),
          padding: const .symmetric(horizontal: 9, vertical: 5),
          options: ControlSkin.nativeEdges,
        ),
        child: band.label,
      ),
      child: Div(
        semantics: .new(
          container: true,
          properties: .new(
            label: '移动${band.label}',
            value: '第 ${index + 1} 项，共 ${last + 1} 项',
            increasedValue: index == last ? null : '第 ${index + 2} 项',
            decreasedValue: index == 0 ? null : '第 $index 项',
            onIncrease: index == last ? null : () => _move(band.value, index + 1),
            onDecrease: index == 0 ? null : () => _move(band.value, index - 1),
          ),
        ),
        style: .new(
          width: 11,
          height: widget.gripHeight,
          alignment: .center,
          cursor: SystemMouseCursors.move,
          onHover: .new(bgColor: s.hotFill),
          onFocusVisible: s.innerFocus,
        ),
        event: .new(behavior: .opaque, onKeyDown: key, onKeyRepeat: key),
        child: CustomPaint(size: .new(6, widget.gripHeight), painter: _Grip(s, MediaQuery.devicePixelRatioOf(context))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bands.isEmpty) return const SizedBox.shrink();
    final skin = ControlSkin.of(context);
    final rtl = Directionality.of(context) == .rtl;
    return LayoutBuilder(
      builder: (context, box) {
        final widths = _widths(box.maxWidth);
        Widget strip(WinRebarBand<T> band, int index) {
          final grip = _movable && widths[index] >= 16;
          final row = Row(
            children: [
              if (grip) _grip(band, index, skin, rtl),
              Expanded(child: band.child),
            ],
          );
          return SizedBox(
            key: ValueKey(band.value),
            width: widths[index],
            child: DragTarget<_DragBand<T>>(
              onWillAcceptWithDetails: (drop) => _movable && drop.data.owner == this && drop.data.value != band.value,
              onAcceptWithDetails: (drop) => _move(drop.data.value, index),
              builder: (_, candidates, _) {
                final hover = _movable && candidates.isNotEmpty;
                return Div(
                  style: .new(
                    bgColor: hover ? skin.hotFill : null,
                    outline: hover
                        ? .new(outlineWidth: 1, outlineStyle: .solid, outlineColor: skin.stroke, outlineOffset: -1)
                        : null,
                  ),
                  child: row,
                );
              },
            ),
          );
        }

        return Wrap(
          crossAxisAlignment: .center,
          children: [for (final (i, band) in widget.bands.indexed) strip(band, i)],
        );
      },
    );
  }
}

/// 以物理像素画两列凹点，不为每个点创建单独的控件。
class _Grip extends CustomPainter {
  const _Grip(this.skin, this.ratio);
  final ControlSkin skin;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final step = math.max(3, (3 * ratio).round());
    final dot = math.max(1, step ~/ 2);
    final count = math.max(0, ((size.height * ratio - step * 2) / step).floor());
    final origin = ((size.height * ratio - (count - 1) * step - dot) / 2).round();
    final left = ((size.width * ratio - step - dot) / 2).round();
    final paint = Paint()
      ..isAntiAlias = false
      ..color = skin.muted;
    for (var i = 0; i < count; i++) {
      for (var j = 0; j < 2; j++) {
        canvas.drawRect(
          .fromLTWH((left + j * step) / ratio, (origin + i * step) / ratio, dot / ratio, dot / ratio),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Grip oldDelegate) => oldDelegate.skin != skin || oldDelegate.ratio != ratio;
}
