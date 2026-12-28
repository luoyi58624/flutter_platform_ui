import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'taskbar.dart';

/// 工作区永远按“占用的面积”计算，而浮出面板始终避开完整任务栏。
/// 自动隐藏只占两像素，悬停、展开开始菜单和窗口预览都不会挤压已经最大化的应用。
class DockLayout {
  DockLayout(this.size, DesktopPreferences prefs)
    : edge = prefs.taskbarEdge,
      compact = prefs.compactTaskbar,
      autoHide = prefs.autoHideTaskbar,
      requested = prefs.taskbarLanes;

  final Size size;
  final WinTaskbarEdge edge;
  final bool compact, autoHide;
  final int requested;

  int capacity(WinTaskbarEdge side) {
    final space = side.vertical ? size.width - 320 : size.height - 235;
    return (space / side.thickness(compact: compact)).floor().clamp(1, side.vertical ? 3 : 4);
  }

  int get lanes => requested.clamp(1, capacity(edge));
  double get extent => edge.thickness(compact: compact) * lanes;
  Rect get work => _area(autoHide ? 2 : extent);
  Rect get panels => _area(extent);
  Rect get bar => bounds(edge, lanes);

  /// 根 Overlay 跨窗口定位，不能从窗口内部的 MediaQuery 得知任务栏占用的区域。
  /// 与开始菜单共用逻辑桌面的浮层边界；同侧已有的安全边距取较大值，不重复相加。
  MediaQueryData overlayMedia(MediaQueryData host) {
    final area = panels;
    EdgeInsets reserve(EdgeInsets inset) => .fromLTRB(
      math.max(inset.left, area.left),
      math.max(inset.top, area.top),
      math.max(inset.right, size.width - area.right),
      math.max(inset.bottom, size.height - area.bottom),
    );
    final padding = reserve(host.padding);
    return host.copyWith(
      size: size,
      padding: padding,
      viewPadding: host.viewPadding == host.padding ? padding : reserve(host.viewPadding),
    );
  }

  Rect _area(double thickness) => switch (edge) {
    .left => Rect.fromLTWH(thickness, 0, size.width - thickness, size.height),
    .right => Rect.fromLTWH(0, 0, size.width - thickness, size.height),
    .top => Rect.fromLTWH(0, thickness, size.width, size.height - thickness),
    .bottom => Rect.fromLTWH(0, 0, size.width, size.height - thickness),
  };

  Rect bounds(WinTaskbarEdge side, int count) {
    final w = side.thickness(compact: compact) * count;
    return switch (side) {
      .left => Rect.fromLTWH(0, 0, w, size.height),
      .right => Rect.fromLTWH(size.width - w, 0, w, size.height),
      .top => Rect.fromLTWH(0, 0, size.width, w),
      .bottom => Rect.fromLTWH(0, size.height - w, size.width, w),
    };
  }

  Offset get hidden {
    final fraction = 1 - 2 / extent;
    return switch (edge) {
      .left => Offset(-fraction, 0),
      .right => Offset(fraction, 0),
      .top => Offset(0, -fraction),
      .bottom => Offset(0, fraction),
    };
  }

  /// 目标在边缘带内才迁移。拖回中央、取消指针或按 Esc 都能保持原布局。
  (WinTaskbarEdge, int) target(Offset point, DesktopPreferences prefs, {required bool resize}) {
    final distances = <WinTaskbarEdge, double>{
      .top: point.dy,
      .bottom: size.height - point.dy,
      .left: point.dx,
      .right: size.width - point.dx,
    };
    if (resize) {
      final count = (distances[edge]! / edge.thickness(compact: compact)).round();
      return (edge, count.clamp(1, capacity(edge)));
    }
    final closest = distances.entries.reduce((a, b) => a.value <= b.value ? a : b);
    if (closest.value > math.min(size.shortestSide / 4, 140)) return (edge, lanes);
    final side = closest.key;
    return (side, (side.vertical ? prefs.taskbarColumns : prefs.taskbarRows).clamp(1, capacity(side)));
  }
}

/// 只负责停靠、拖放预览与自动收起。鼠标直接跟踪相对桌面的坐标以兼容显示缩放和纵向屏幕。
class const TaskbarDock({super.key, required final DockLayout layout, required final GlobalKey barKey})
    extends StatefulWidget {
  @override
  State<TaskbarDock> createState() => _DockState();
}

class _DockState extends State<TaskbarDock> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  DockLayout get layout => widget.layout;

  Timer? _leave;
  bool _hover = false, _menu = false;
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _resize = false;
  (WinTaskbarEdge, int)? _target;

  @override
  void dispose() {
    _leave?.cancel();
    _reset();
    super.dispose();
  }

  void _enter() {
    _leave?.cancel();
    if (_hover) return;
    if (layout.autoHide) {
      setState(() => _hover = true);
    } else {
      _hover = true;
    }
  }

  void _exit() {
    _leave?.cancel();
    if (!_hover) return;
    if (layout.autoHide) {
      _leave = Timer(const Duration(milliseconds: 340), () => setState(() => _hover = false));
    } else {
      _hover = false;
    }
  }

  VoidCallback? _unlock;

  void _reset() {
    _unlock?.call();
    _unlock = null;
    if (_pointer != null) FocusManager.instance.removeEarlyKeyEventHandler(_escape);
    _target = null;
    _pointer = null;
  }

  KeyEventResult _escape(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != .escape || _pointer == null) return .ignored;
    setState(_reset);
    return .handled;
  }

  void _down(PointerEventDetails details, bool resize) {
    final e = details.pointerEvent;
    if (e.buttons != kPrimaryButton) return;
    session.dismiss();
    if (prefs.lockTaskbar || _pointer != null) return;
    _unlock = details.lockMouseDrag();
    _pointer = e.pointer;
    _origin = e.position;
    _resize = resize;
    FocusManager.instance.addEarlyKeyEventHandler(_escape);
  }

  void _move(PointerMoveEvent e) {
    if (_pointer != e.pointer || prefs.lockTaskbar) return;
    if (_target == null && (e.position - _origin).distanceSquared < 16) return;
    final box = context.findRenderObject()! as RenderBox;
    final next = layout.target(box.globalToLocal(e.position), prefs, resize: _resize);
    if (next != _target) setState(() => _target = next);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    final next = _target;
    setState(_reset);
    if (next == null || e is PointerCancelEvent || prefs.lockTaskbar || next == (layout.edge, layout.lanes)) return;
    prefs.update((p) {
      p.taskbarEdge = next.$1;
      if (_resize) p.taskbarLanes = next.$2;
    });
  }

  Widget _handle({bool resize = false}) => Div(
    event: .new(
      cursor: prefs.lockTaskbar
          ? MouseCursor.defer
          : !resize
          ? SystemMouseCursors.move
          : layout.edge.vertical
          ? SystemMouseCursors.resizeLeftRight
          : SystemMouseCursors.resizeUpDown,
    ),
    child: Div(
      key: ValueKey(resize ? 'resize-taskbar' : 'taskbar-space'),
      style: .new(width: '100%', height: '100%'),
      event: .new(
        behavior: .opaque,
        onPointerDown: (e) => _down(e, resize),
        onPointerMove: (e) => _move(e.pointerEvent as PointerMoveEvent),
        onPointerUp: (e) => _end(e.pointerEvent),
        onPointerCancel: _end,
      ),
    ),
  );

  Widget _bar(bool visible) {
    final edge = layout.edge;
    return Positioned.fromRect(
      rect: layout.bar,
      child: Div(
        style: .new(
          transform: .translate(
            visible ? 0 : layout.hidden.dx * layout.bar.width,
            visible ? 0 : layout.hidden.dy * layout.bar.height,
          ),
          transition: [
            .field(
              .transform,
              prefs.animations && layout.autoHide ? const Duration(milliseconds: 125) : Duration.zero,
              Curves.easeOutCubic,
            ),
          ],
        ),
        child: Div(
          key: widget.barKey,
          event: .new(onPointerEnter: (_) => _enter(), onPointerExit: (_) => _exit()),
          child: Div(
            event: .new(
              behavior: .deferToChild,
              onPointerDown: (_) => _enter(),
              onPointerUp: (e) {
                if (e.pointerEvent.kind != PointerDeviceKind.mouse) _exit();
              },
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: DesktopTaskbar(
                    lanes: layout.lanes,
                    background: _handle(),
                    onMenuChanged: (open) {
                      if (mounted && _menu != open) setState(() => _menu = open);
                    },
                  ),
                ),
                if (!prefs.lockTaskbar && visible)
                  Positioned(
                    left: edge == .left ? null : 0,
                    right: edge == .right ? null : 0,
                    top: edge == .top ? null : 0,
                    bottom: edge == .bottom ? null : 0,
                    width: edge.vertical ? 4 : null,
                    height: edge.vertical ? null : 4,
                    child: _handle(resize: true),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([session.preview, session.draggingApp]),
      builder: (context, _) {
        final app = session.preview.value;
        final visible =
            !layout.autoHide ||
            _hover ||
            _menu ||
            session.panel.value != .none ||
            app != null ||
            _target != null ||
            session.draggingApp.value != null;
        return Stack(
          children: [
            _bar(visible),
            if (_target case (final side, final count))
              Positioned.fromRect(
                rect: layout.bounds(side, count),
                child: Div(
                  style: .new(pointerEvents: .none),
                  child: Div(
                    key: const ValueKey('taskbar-outline'),
                    style: .new(
                      bgColor: prefs.accent.withValues(alpha: .24),
                      border: .all(borderColor: prefs.accent, borderWidth: 2),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
