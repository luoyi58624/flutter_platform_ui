import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'glass.dart';

/// 分段控件和标签栏共用一块移动的选中底板。只负责绘制，命中与提交仍由 TouchAction 处理。
class GlassSelection extends StatefulWidget {
  const GlassSelection({super.key, required this.modern, required this.child, this.tabs = false, this.onHoldChanged});

  final bool modern, tabs;
  final Widget child;

  /// 触摸预览时允许宿主把强调色交给按住的标签，不改动页面选中状态。
  final ValueChanged<bool>? onHoldChanged;

  /// 保留基础项的语义、焦点、禁用和激活逻辑；不在滑动预览时改写选中值。
  static Widget item(Div row) => _Cell(row);

  @override
  State<GlassSelection> createState() => _SelectionState();
}

/// 记录实际布局而非按总宽估算，兼容非等宽选项、RTL、文字缩放与重排。
class _Cell extends StatefulWidget {
  const _Cell(this.row);

  final Div row;

  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  _SelectionState? _owner;

  @override
  Widget build(BuildContext context) {
    final owner = _owner ??= context.findAncestorStateOfType<_SelectionState>()!;
    owner._cells.add(this);
    owner._measure();
    return TouchAction(enabled: !widget.row.disabled, child: widget.row);
  }

  @override
  void deactivate() {
    _owner?._cells.remove(this);
    _owner?._measure();
    _owner = null;
    super.deactivate();
  }
}

typedef _Plate = ({Rect rect, bool pressed, Alignment light});

class _SelectionState extends State<GlassSelection> with GlassSurface {
  final _cells = <_CellState>{};
  final _plate = ValueNotifier<_Plate?>(null);
  Offset? _finger;
  Offset? _anchor;
  bool _queued = false;

  @override
  bool get needsLens => widget.modern;

  @override
  Filter get glassBackdrop => const .new(blur: 1.5, saturate: 1.4);

  /// 选中状态由 ButtonGroup 或 BottomTabBar 在布局时给出，等整排排好再读取。
  void _measure() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _update();
    });
  }

  void _track(Offset? point) {
    if ((_finger == null) != (point == null)) widget.onHoldChanged?.call(point != null);
    _finger = point;
    if (point == null) {
      _anchor = null;
      // 同一笔松手会先后更新按压态和业务值，合在一次布局里读取最终目标。
      _measure();
      WidgetsBinding.instance.scheduleFrame();
    } else {
      _update();
    }
  }

  /// 在指尖附近连续移动，经过每格中心略有吸附。离开或经过禁用项时退回已选位置。
  void _update() {
    final root = context.findRenderObject()! as RenderBox;
    final point = _finger == null ? null : root.globalToLocal(_finger!);
    Rect? selected, hovered;
    for (final cell in _cells) {
      final box = cell.context.findRenderObject()! as RenderBox;
      if (!box.hasSize || box.size.isEmpty) continue;
      final bounds = box.localToGlobal(.zero, ancestor: root) & box.size;
      if (cell.widget.row.selected) selected = bounds;
      if (point != null && bounds.contains(point) && !cell.widget.row.disabled) hovered = bounds;
    }
    if (point == null || hovered == null) {
      _plate.value = selected == null ? null : (rect: selected, pressed: false, light: .center);
      return;
    }

    final center = hovered.center;
    final anchor = _anchor ??= point - center;
    final dx = (point.dx - anchor.dx - center.dx).clamp(-hovered.width / 2, hovered.width / 2);
    final dy = (point.dy - anchor.dy - center.dy).clamp(-hovered.height / 2, hovered.height / 2);
    // 在首尾增加阻尼，避免手指靠近轨道边缘时把半个透镜拖出控件。
    final x = center.dx + dx * (widget.modern ? .84 : .75);
    final edge = math.min(hovered.width, root.size.width) / 2;
    final bound = x.clamp(edge, root.size.width - edge);
    final shift = Offset(bound + (x - bound) * .13 - center.dx, widget.modern ? dy * .18 : 0);
    final rect = hovered.shift(shift);
    _plate.value = (
      rect: rect,
      pressed: true,
      light: .new(
        ((point.dx - rect.center.dx) * 2 / rect.width).clamp(-1, 1),
        ((point.dy - rect.center.dy) * 2 / rect.height - .4).clamp(-1, 1),
      ),
    );
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final contrast = MediaQuery.highContrastOf(context);
    final vars = Div.of(context);
    final rest = widget.tabs
        ? vars.textColor.withValues(alpha: contrast ? .22 : (vars.isDark ? .14 : .075))
        : Color(vars.isDark ? 0xff636366 : 0xffffffff);
    return TouchActionScope(
      allowMouseDrag: true,
      onPositionChanged: _track,
      child: Stack(
        fit: .passthrough,
        clipBehavior: .none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<_Plate?>(
                valueListenable: _plate,
                builder: (_, plate, _) {
                  if (plate == null) return const SizedBox.shrink();
                  final target = plate.rect;
                  return TweenAnimationBuilder<Rect?>(
                    tween: RectTween(begin: target, end: target),
                    duration: reduce ? .zero : Duration(milliseconds: plate.pressed ? 55 : 310),
                    curve: plate.pressed ? Curves.easeOutCubic : Curves.easeOutBack,
                    builder: (_, rect, _) => TweenAnimationBuilder<double>(
                      tween: .new(begin: 0, end: plate.pressed && widget.modern ? 1.0 : 0.0),
                      duration: reduce ? .zero : Duration(milliseconds: plate.pressed ? 140 : 220),
                      curve: plate.pressed ? Curves.easeOutBack : Curves.easeOutCubic,
                      builder: (_, lift, _) =>
                          _indicator(plate, rect!, rest, lift, dark: vars.isDark, reduce: reduce, contrast: contrast),
                    ),
                  );
                },
              ),
            ),
          ),
          NotificationListener<SizeChangedLayoutNotification>(
            onNotification: (_) {
              _measure();
              return false;
            },
            child: SizeChangedLayoutNotifier(child: widget.child),
          ),
        ],
      ),
    );
  }

  /// 只拉伸透明底板，不改变文字或热区。拖得越快，追赶指尖的前缘越长。
  Widget _indicator(
    _Plate plate,
    Rect rect,
    Color rest,
    double lift, {
    required bool dark,
    required bool reduce,
    required bool contrast,
  }) {
    final glass = lift > .01 && !contrast;
    final lag = (plate.rect.center.dx - rect.center.dx).clamp(-32.0, 32.0);
    final scale = reduce ? 0.0 : lift;
    final shape = Rect.fromLTRB(
      rect.left - (4 - math.min(0.0, lag * .3)) * scale,
      rect.top - 4 * scale,
      rect.right + (4 + math.max(0.0, lag * .3)) * scale,
      rect.bottom + 4 * scale,
    );
    final tint = Color(dark ? 0x18ffffff : 0x28ffffff);
    return Stack(
      clipBehavior: .none,
      children: [
        Positioned.fromRect(
          rect: shape,
          child: Div(
            style: .new(
              borderRadius: .circular(widget.modern ? 999 : 7),
              bgColor: glass ? Color.lerp(rest, tint, lift.clamp(0, 1)) : rest,
              backdropFilter: glass ? glassFilter : null,
              gradient: glass ? GlassSurface.glow(plate.light, dark: dark, lift: lift) : null,
              boxShadow: glass
                  ? GlassSurface.reflections
                  : widget.tabs
                  ? null
                  : const [.new(color: .new(0x20000000), blurRadius: 3, offset: .new(0, 1))],
            ),
          ),
        ),
      ],
    );
  }
}
