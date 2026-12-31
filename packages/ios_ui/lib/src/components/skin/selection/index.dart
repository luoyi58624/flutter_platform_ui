import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;

import '../glass.dart';
import '../index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 分段与页内标签共用尺寸协议。具体数值由各自的版本文件提供。
typedef StripSkin = ({
  double inset,
  double radius,
  double itemRadius,
  double minHeight,
  double pressedOpacity,
  double? pressedScale,
});

/// 同一栏的所有项复用按压样式；减少动态效果时不缩放。
extension StripFeedback on StripSkin {
  Style pressed({required bool animated}) {
    final scale = pressedScale;
    return .new(opacity: pressedOpacity, transform: animated && scale != null ? .scale(scale) : null);
  }
}

/// 只在液态玻璃外观且允许动画时启用标签缩放过渡。
extension SelectionMotion on ControlSkin {
  List<TransitionStyle>? selectionTransition(BuildContext context) =>
      liquid && MediaQuery.maybeDisableAnimationsOf(context) != true ? _liftTransition : null;
}

/// 分段控件和标签栏共用一块移动的选中底板。只负责绘制，命中与提交仍由 TouchAction 处理。
class GlassSelection extends StatefulWidget {
  const GlassSelection({
    super.key,
    required this.skin,
    required this.child,
    required this.followFinger,
    this.tabs = false,
    this.allowMouseDrag = false,
    this.onHoldChanged,
  });

  final ControlSkin skin;
  final bool tabs;

  /// 分段控件允许鼠标拖选；页签和导航操作的滑选只响应触摸。
  final bool allowMouseDrag;

  /// 单排跟随独立于底板外观；工具栏的每一组有自己的跟随范围。
  final bool followFinger;
  final Widget child;

  /// 触摸预览时允许宿主把强调色交给按住的标签，不改动页面选中状态。
  final ValueChanged<bool>? onHoldChanged;

  /// 保留基础项的语义、焦点、禁用和激活逻辑。工具栏用 [pressOrigin] 标记只在起跳时
  /// 使用的激活项，不为独立的开关命令额外绘制常驻底板。
  static Widget item(Div row, {bool requireDirectHit = false, bool pressOrigin = false}) =>
      _Cell(row, requireDirectHit, pressOrigin);

  @override
  State<GlassSelection> createState() => _SelectionState();
}

/// 记录实际布局而非按总宽估算，兼容非等宽选项、RTL、文字缩放与重排。
class _Cell extends StatefulWidget {
  const _Cell(this.row, this.requireDirectHit, this.pressOrigin);

  final Div row;
  final bool requireDirectHit;
  final bool pressOrigin;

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
    return TouchAction(enabled: !widget.row.disabled, requireDirectHit: widget.requireDirectHit, child: widget.row);
  }

  @override
  void deactivate() {
    _owner?._cells.remove(this);
    _owner?._measure();
    _owner = null;
    super.deactivate();
  }
}

typedef _Indicator = ({Rect rect, Style style});
typedef _Plate = ({Rect rect, bool pressed, bool dragging, Alignment light, _Jump? jump});

class _SelectionState extends State<GlassSelection> with GlassSurface {
  final _cells = <_CellState>{};
  final _plate = ValueNotifier<_Plate?>(null);
  final _rail = <({Rect bounds, bool enabled})>[];
  Rect? _selected;
  Rect? _lastDrawn;
  Offset? _finger;
  Offset? _anchor;
  bool _following = false;
  bool _dragging = false;
  bool _queued = false;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
  }

  @override
  bool get needsLens => widget.skin.liquid;

  @override
  Filter get glassBackdrop => const .new(blur: 1.5, saturate: 1.4);

  /// 选中状态由 ButtonGroup 或 BottomTabBar 在布局时给出，等整排排好再读取。
  void _measure() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _readLayout();
    });
  }

  void _track(Offset? point) {
    final down = _finger == null && point != null;
    if (down || point == null) widget.onHoldChanged?.call(point != null);
    _finger = point;
    if (point == null) {
      _anchor = null;
      // 同一笔松手会先后更新按压态和业务值，合在一次布局里读取最终目标。
      _measure();
      WidgetsBinding.instance.scheduleFrame();
    } else if (down) {
      _following = widget.followFinger;
      _dragging = false;
      _readLayout();
    } else {
      _dragging = true;
      _update();
    }
  }

  /// 按下或重新布局时才测量。拖动中复用物理顺序，避免每个指针事件都遍历渲染树。
  void _readLayout() {
    final root = context.findRenderObject()! as RenderBox;
    _rail.clear();
    _selected = null;
    Rect? origin;
    var origins = 0;
    for (final cell in _cells) {
      final box = cell.context.findRenderObject()! as RenderBox;
      if (!box.hasSize || box.size.isEmpty) continue;
      final bounds = box.localToGlobal(.zero, ancestor: root) & box.size;
      if (cell.widget.row.selected) _selected = bounds;
      if (cell.widget.pressOrigin) {
        origin = bounds;
        origins++;
      }
      _rail.add((bounds: bounds, enabled: !cell.widget.row.disabled));
    }
    _rail.sort((a, b) => a.bounds.center.dx.compareTo(b.bounds.center.dx));
    // 多个工具可同时激活，不凭挂载顺序猜测起点。
    _update(origin: origins == 1 ? origin : null);
  }

  /// 只对整条轨道的两端施加阻尼。跨越选项时按中心插值尺寸，保持触点与透镜的初始偏移，
  /// 避免偏心起手时提前撞上半格限制、换格后再突然跳走。
  Rect _follow(Offset position) {
    final first = _rail.first.bounds;
    final last = _rail.last.bounds;
    final x = position.dx.clamp(first.center.dx, last.center.dx);
    var rect = first;
    for (var i = 1; i < _rail.length; i++) {
      final next = _rail[i].bounds;
      if (x <= next.center.dx && next.center.dx > rect.center.dx) {
        rect = .lerp(rect, next, (x - rect.center.dx) / (next.center.dx - rect.center.dx))!;
        break;
      }
      rect = next;
    }
    final overflow = position.dx - x;
    final dx = overflow * 9 / (overflow.abs() + 64);
    return rect.shift(.new(dx, widget.skin.liquid ? _drift(position, rect) : 0));
  }

  /// 跟随模式允许指针离开整栏，但是否可以提交仍由 TouchActionScope 校验。
  void _update({Rect? origin}) {
    final root = context.findRenderObject()! as RenderBox;
    final point = _finger == null ? null : root.globalToLocal(_finger!);
    final needsHit = !_following || _anchor == null;
    Rect? hit;
    if (point != null && needsHit) {
      for (final cell in _rail) {
        if (cell.enabled && cell.bounds.contains(point)) {
          hit = cell.bounds;
          break;
        }
      }
    }
    if (point == null || _rail.isEmpty || (needsHit && hit == null)) {
      final selected = _selected;
      if (selected == null) _lastDrawn = null;
      _plate.value = selected == null
          ? null
          : (rect: selected, pressed: false, dragging: false, light: .center, jump: null);
      return;
    }
    final animated = widget.skin.liquid && !_reduce;
    var jump = animated ? _plate.value?.jump : null;
    if (_anchor == null) {
      final from = _selected ?? origin;
      jump = animated && from != null && from != hit ? (from: from, to: hit!, drag: 0) : null;
    }
    final anchor = _anchor ??= point - hit!.center;
    final position = point - anchor;
    final rect = _follow(position);
    _plate.value = (
      rect: rect,
      pressed: true,
      dragging: _dragging,
      jump: jump?.follow(position),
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
    final reduce = _reduce;
    final contrast = MediaQuery.highContrastOf(context);
    final vars = Div.of(context);
    final rest = widget.tabs
        ? vars.textColor.withValues(alpha: contrast ? .22 : (vars.isDark ? .14 : .075))
        : Color(vars.isDark ? 0xff636366 : 0xffffffff);
    return TouchActionScope(
      allowMouseDrag: widget.allowMouseDrag,
      followAxis: widget.followFinger ? .horizontal : null,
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
                  Widget paint(_Plate item, Rect rect, double lift) =>
                      _indicator(item, rect, rest, lift, dark: vars.isDark, reduce: reduce, contrast: contrast);
                  if (widget.skin.liquid && !reduce) return _GlassMotion(plate: plate, paint: paint);
                  if (plate == null) return const SizedBox.shrink();
                  if (reduce) return paint(plate, plate.rect, widget.skin.liquid && plate.pressed ? 1 : 0);
                  return _classicMotion(plate, paint);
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

  List<BoxShadow>? get _restingShadow =>
      widget.tabs ? null : const [.new(color: .new(0x20000000), blurRadius: 3, offset: .new(0, 1))];

  /// 在同一坐标系内记录最近绘制位置；两套材质共享命中、拖动和松手吸附。
  Widget _indicator(
    _Plate plate,
    Rect rect,
    Color rest,
    double lift, {
    required bool dark,
    required bool reduce,
    required bool contrast,
  }) {
    _lastDrawn = rect;
    final frame = widget.skin.liquid
        ? _ios26(plate, rect, rest, lift, dark: dark, reduce: reduce, contrast: contrast)
        : _ios18(rect, rest);
    return Stack(
      clipBehavior: .none,
      children: [
        Positioned.fromRect(
          rect: frame.rect,
          child: Div(style: frame.style),
        ),
      ],
    );
  }
}
