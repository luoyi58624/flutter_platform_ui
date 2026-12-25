// ignore_for_file: prefer_initializing_formals — 命名参数映射私有字段。

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag, DragEndDetails, DragStartDetails, DragUpdateDetails, Velocity;

import '../../../../flutter_widgets.dart';

import '../nested/scroll.dart' show nestedScrollNodeOf;
import '../nested/chain.dart' show NestedScrollChain;

/// 在某个滚动位置上开始一次官方拖动。
typedef DragOpener = Drag Function(DragStartDetails start, VoidCallback onCancelled);

/// [position] 在手指位移 [delta] 指向的方向上是否还有行程。
///
/// [delta] 是沿滚动轴的屏幕位移，按 [position] 自己的 axisDirection 换算成滚动方向。
bool canDragBy(ScrollPosition position, double delta) {
  // 越界回弹中的位置仍由自己接住，避免把回弹过程交给祖先。
  if (!position.hasPixels || !position.hasContentDimensions || position.outOfRange) return true;
  final forward = axisDirectionIsReversed(position.axisDirection) ? delta > 0 : delta < 0;
  // 距边界不足一个物理像素视为贴边，否则惯性停在边界前的残余会锁住整段手势。
  final slack = position.physics.toleranceFor(position).distance;
  return forward
      ? position.pixels < position.maxScrollExtent - slack
      : position.pixels > position.minScrollExtent + slack;
}

/// 选出接收本次拖动的位置：从 [origin] 起向外，第一个在 [delta] 方向仍有行程的同轴位置。
///
/// 整条链都贴边时交给最外层，由它按自身物理处理越界；显式禁止用户滚动的祖先不参与。
/// [host] 是 [origin] 所在滚动视图的上下文，为 null 时不向外查找。
ScrollPosition resolveDragTarget(ScrollPosition origin, BuildContext? host, double delta) {
  if (host == null || canDragBy(origin, delta)) return origin;
  var target = origin;
  var state = host.findAncestorStateOfType<ScrollableState>();
  while (state != null) {
    final position = state.position;
    if (position.axis == origin.axis &&
        position.hasContentDimensions &&
        position.physics.shouldAcceptUserOffset(position)) {
      target = position;
      if (canDragBy(position, delta)) break;
    }
    state = state.context.findAncestorStateOfType<ScrollableState>();
  }
  return target;
}

final _openers = Expando<DragOpener>();

/// 登记 [position] 接收拖动的入口，传 null 注销。
///
/// 位置类不可重写的宿主（分页）用它让接力过来的拖动与自己起手的拖动走同一入口。
void registerDragOpener(ScrollPosition position, DragOpener? opener) => _openers[position] = opener;

/// 在 [position] 上开始一次拖动，优先使用登记的入口。
Drag openDrag(ScrollPosition position, DragStartDetails start, VoidCallback onCancelled) =>
    (_openers[position] ?? position.drag)(start, onCancelled);

/// 官方拖动代理：第一段非零位移到来时选定接收位置，之后整个手势保持归属。
///
/// 起手位置在拖动方向已经贴边时交给 [resolveDragTarget] 选出的祖先；本层一旦接收，
/// 途中撞到边界也不换层。
final class RelayDrag implements Drag {
  /// 为 [origin] 上识别出的拖动选层。
  ///
  /// [moved] 是识别器胜出时手指沿滚动轴已经移动的屏幕位移，为零时等第一段位移再决定。
  /// [openOwn] 在本层接收时开始拖动；[onPassed] 在本层不参与本次拖动时调用，用于释放按下时的 hold。
  RelayDrag({
    required ScrollPosition origin,
    required BuildContext? Function() host,
    required bool Function() alive,
    required DragStartDetails start,
    required VoidCallback onCancelled,
    required DragOpener openOwn,
    VoidCallback? onPassed,
    double moved = 0,
  }) : _origin = origin,
       _host = host,
       _alive = alive,
       _start = start,
       _onCancelled = onCancelled,
       _openOwn = openOwn,
       _onPassed = onPassed {
    if (moved != 0) _target = _open(moved);
  }

  final ScrollPosition _origin;
  final BuildContext? Function() _host;
  final bool Function() _alive;
  final DragStartDetails _start;
  final VoidCallback _onCancelled;
  final DragOpener _openOwn;
  final VoidCallback? _onPassed;
  Drag? _target;
  bool _closed = false;

  Drag _open(double delta) {
    final target = resolveDragTarget(_origin, _host(), delta);
    if (identical(target, _origin)) return _openOwn(_start, _close);
    _onPassed?.call();
    return openDrag(target, _start, _close);
  }

  // Scrollable 要求 end / cancel 返回前已收到取消回调，这里保证只通知一次。
  void _close() {
    _target = null;
    if (_closed) return;
    _closed = true;
    _onCancelled();
  }

  @override
  void update(DragUpdateDetails details) {
    if (_closed) return;
    var target = _target;
    if (target == null) {
      if (!_alive()) {
        _close();
        return;
      }
      final delta = details.primaryDelta ?? 0;
      if (delta == 0) return;
      target = _target = _open(delta);
    }
    target.update(details);
  }

  @override
  void end(DragEndDetails details) {
    final target = _target;
    if (target == null) {
      _onPassed?.call();
    } else {
      target.end(details);
    }
    _close();
  }

  @override
  void cancel() {
    final target = _target;
    if (target == null) {
      _onPassed?.call();
    } else {
      target.cancel();
    }
    _close();
  }
}

/// 在官方 Drag 之上分配位移，让位置类不可重写的宿主（分页）接入协作链。
///
/// 每段位移按「协作方 pre → 本层 → 协作方 post」分配后再交给官方 Drag，松手速度先过协作方。
/// 惯性仍由官方物理独自处理，不经过协作链。
final class ChainedDrag implements Drag {
  ChainedDrag._(this._position, this._chain, this._onCancelled);

  /// 在 [position] 上开始拖动；[host] 上方没有协作方时直接返回官方 Drag。
  static Drag open(ScrollPosition position, BuildContext host, DragStartDetails start, VoidCallback onCancelled) {
    final chain = NestedScrollChain.fromNode(nestedScrollNodeOf(host), axis: position.axis);
    if (chain == null) return position.drag(start, onCancelled);
    final drag = ChainedDrag._(position, chain, onCancelled);
    drag._drag = position.drag(start, drag._interrupted);
    chain.start(position, .touchDrag);
    return drag;
  }

  final ScrollPosition _position;
  final NestedScrollChain _chain;
  final VoidCallback _onCancelled;
  late final Drag _drag;
  bool _settled = false;

  bool get _reversed => axisDirectionIsReversed(_position.axisDirection);

  Offset _onAxis(double value) => _position.axis == Axis.horizontal ? Offset(value, 0) : Offset(0, value);

  // 官方在 Drag 结束、取消或被其他滚动命令接管时回调；最后一种没有松手信号，按取消结清协作方。
  void _interrupted() {
    if (!_settled) {
      _settled = true;
      _chain
        ..cancel()
        ..end();
    }
    _onCancelled();
  }

  @override
  void update(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    if (_settled || delta == 0) {
      _drag.update(details);
      return;
    }
    // 协作链使用滚动方向的位移，与官方 ScrollDragController 的换算一致。
    final reversed = _reversed;
    final scroll = reversed ? -delta : delta;
    var rest = scroll - _chain.preScroll(scroll, .touchDrag);
    final position = _position;
    final room = math.max(
      0.0,
      rest > 0 ? position.pixels - position.minScrollExtent : position.maxScrollExtent - position.pixels,
    );
    // 本层范围内走不完的部分先问协作方，仍有剩余才成为本层自己的越界量。
    if (rest.abs() > room) rest -= _chain.postScroll(rest - rest.sign * room, .touchDrag);
    if (rest == scroll) {
      _drag.update(details);
      return;
    }
    if (rest == 0) return;
    final primary = reversed ? -rest : rest;
    _drag.update(
      DragUpdateDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        delta: _onAxis(primary),
        primaryDelta: primary,
        globalPosition: details.globalPosition,
        localPosition: details.localPosition,
        kind: details.kind,
      ),
    );
  }

  @override
  void end(DragEndDetails details) {
    var forwarded = details;
    final velocity = details.primaryVelocity;
    if (!_settled && velocity != null) {
      final reversed = _reversed;
      final scroll = reversed ? -velocity : velocity;
      final rest = _chain.preFling(scroll);
      if (rest != scroll) {
        final primary = reversed ? -rest : rest;
        forwarded = DragEndDetails(
          velocity: Velocity(pixelsPerSecond: _onAxis(primary)),
          primaryVelocity: primary,
          globalPosition: details.globalPosition,
          localPosition: details.localPosition,
        );
      }
    }
    final settling = !_settled;
    _settled = true;
    _drag.end(forwarded);
    if (settling) _chain.end();
  }

  @override
  void cancel() {
    final settling = !_settled;
    _settled = true;
    // 先让协作方撤销已拉出的状态，取消不能被当作松手。
    if (settling) _chain.cancel();
    _drag.cancel();
    if (settling) _chain.end();
  }
}
