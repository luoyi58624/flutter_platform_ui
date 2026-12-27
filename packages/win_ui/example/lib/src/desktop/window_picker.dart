import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'session.dart';

enum _Picker { alt, control, sticky, snap }

/// Alt+Tab、Ctrl+F6 与贴靠助手共用一个预览网格。宿主保留 Alt+Tab 时 Ctrl+F6 仍可用。
/// 没有选择任务时不订阅窗口列表，不创建缩略图，也不拦截鼠标或键盘。
class DesktopWindowPicker extends StatefulWidget {
  const DesktopWindowPicker({super.key});

  @override
  State<DesktopWindowPicker> createState() => DesktopWindowPickerState();
}

class DesktopWindowPickerState extends State<DesktopWindowPicker> with WidgetsBindingObserver {
  late DesktopSession session;
  final _scroll = ScrollController();
  _Picker? _kind;
  List<WinWindow> _items = const [];
  int _selected = 0, _columns = 1;
  WinWindow? _anchor;
  WinWindowMode? _slot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DesktopSession.of(context);
    if (_kind != null && (session != next || _kind == .snap && (!next.prefs.snapping || !next.prefs.snapAssist))) {
      _clear();
    }
    session = next;
  }

  @override
  void dispose() {
    _clear();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != .resumed) _dismiss();
  }

  void _clear() {
    if (_kind == null) return;
    WidgetsBinding.instance.removeObserver(this);
    session.windows.removeListener(_update);
    session.panel.removeListener(_dismiss);
    session.preview.removeListener(_dismiss);
    session.screen.removeListener(_dismiss);
    _kind = null;
    _items = const [];
    _slot = null;
    _anchor = null;
    _selected = 0;
  }

  void _dismiss() {
    if (_kind != null) setState(_clear);
  }

  /// 快照只在开始时排序一次。关闭窗口时保持原来的选中项，若它已关闭则选择相邻项。
  void _update() {
    if (_kind == null) return;
    if (_anchor != null && (!_anchor!.active || _anchor!.mode == .normal || _anchor!.maximized)) {
      _dismiss();
      return;
    }
    final current = _items[_selected];
    final previous = _items.length;
    _items.removeWhere(
      (w) => w.closed || (_slot != null || !session.prefs.switchAllDesktopWindows) && !w.onCurrentWorkspace,
    );
    if (_items.isEmpty) {
      _dismiss();
    } else if (_items.length != previous) {
      final index = _items.indexOf(current);
      setState(() => _selected = index < 0 ? math.min(_selected, _items.length - 1) : index);
    }
  }

  void _open(_Picker kind, List<WinWindow> items, int index, {WinWindow? anchor, WinWindowMode? slot}) {
    _clear();
    if (items.isEmpty) return;
    session.dismiss();
    WidgetsBinding.instance.addObserver(this);
    session.windows.addListener(_update);
    session.panel.addListener(_dismiss);
    session.preview.addListener(_dismiss);
    session.screen.addListener(_dismiss);
    setState(() {
      _kind = kind;
      _items = items;
      _selected = index % items.length;
      _anchor = anchor;
      _slot = slot;
    });
  }

  /// 已经并排的窗口不需要再次选择。非可调尺寸、放不下和属于其他桌面的窗口不能作为候选。
  void assist(WinWindow w) {
    if (!session.prefs.snapping || !session.prefs.snapAssist || !w.active) return;
    final slot = switch (w.mode) {
      .left => WinWindowMode.right,
      .right => WinWindowMode.left,
      .topLeft => WinWindowMode.bottomLeft,
      .bottomLeft => WinWindowMode.topLeft,
      .topRight => WinWindowMode.bottomRight,
      .bottomRight => WinWindowMode.topRight,
      _ => null,
    };
    if (slot == null) return;
    final area = slot.areaFor(session.workArea)!;
    final items = <WinWindow>[];
    for (final other in session.windows.recent) {
      if (other == w || !other.onCurrentWorkspace || !other.resizable) continue;
      if (other.visible && other.mode == slot) return;
      if (other.minimumSize.width <= area.width && other.minimumSize.height <= area.height) items.add(other);
    }
    _open(.snap, items, 0, anchor: w, slot: slot);
  }

  void _choose(WinWindow w) {
    final mode = _slot;
    _dismiss();
    if (mode == null) {
      w.activate();
    } else {
      w.arrange(mode);
    }
  }

  void _close(WinWindow w) {
    if (!w.close() && !w.closed) {
      // 有未保存文档时，在真正的前台窗口上展示保存确认，而非留下遮住它的切换器。
      _dismiss();
      w.activate();
    }
  }

  void _select(int index) => setState(() => _selected = index % _items.length);

  /// 在子窗口处理按键前调用。按住修饰键期间只改变候选，松开时才恢复最小化窗口或切换桌面。
  /// 不依赖一帧后才挂载的焦点节点，快速轻按也按同一顺序切换。
  bool handleKey(KeyEvent event) {
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent) {
      if (_kind == null) return false;
      final released =
          _kind == .control && (key == .controlLeft || key == .controlRight) && !keys.isControlPressed ||
          _kind == .alt && (key == .altLeft || key == .altRight) && !keys.isAltPressed;
      if (released) {
        if (event.synthesized) {
          _dismiss();
        } else {
          _choose(_items[_selected]);
        }
      }
      return true;
    }
    final reverse = keys.isShiftPressed;
    final trigger = !keys.isMetaPressed && (key == .f6 && keys.isControlPressed || key == .tab && keys.isAltPressed);
    if (trigger && (_kind == null || _kind == .snap)) {
      final items = session.switchOrder;
      if (items.isEmpty) return false;
      final index = reverse
          ? items.length - 1
          : items.first.active
          ? 1
          : 0;
      _open(
        key == .f6
            ? .control
            : keys.isControlPressed
            ? .sticky
            : .alt,
        items,
        index,
      );
      return true;
    }
    if (_kind == null) return false;
    if (keys.isMetaPressed) {
      _dismiss();
      return false;
    }
    switch (key) {
      case .escape:
        _dismiss();
      case .enter || .numpadEnter || .space:
        _choose(_items[_selected]);
      case .delete || .f4:
        if (event is KeyDownEvent) _close(_items[_selected]);
      case .f6 || .tab:
        _select(_selected + (reverse ? -1 : 1));
      case .arrowLeft:
        _select(_selected - 1);
      case .arrowRight:
        _select(_selected + 1);
      case .arrowUp:
        _select(_selected - _columns);
      case .arrowDown:
        _select(_selected + _columns);
      case .home:
        _select(0);
      case .end:
        _select(_items.length - 1);
      default:
        // 贴靠建议不阻拦用户接着输入文字。
        if (_kind == .snap) {
          _dismiss();
          return false;
        }
    }
    return true;
  }

  Widget _card(int i, double width, double height) {
    final window = _items[i];
    return SizedBox(
      key: ObjectKey(window),
      width: width,
      height: height,
      child: WinWindowPreview(
        window: window,
        selected: i == _selected,
        onPressed: () => _choose(window),
        onClose: () => _close(window),
      ),
    );
  }

  void _reveal(int index, int columns, double stride) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _kind == null || _selected != index || !_scroll.hasClients) return;
      final pos = _scroll.position;
      final top = index ~/ columns * stride;
      final offset = top < pos.pixels ? top : math.max(pos.pixels, top + stride - pos.viewportDimension);
      final target = offset.clamp(0.0, pos.maxScrollExtent);
      if (target != pos.pixels) _scroll.jumpTo(target);
    });
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    const gap = 8.0;
    final count = _items.length;
    final snap = _slot != null;
    final maxWidth = math.max(1.0, (snap ? box.maxWidth : math.min(box.maxWidth - 18, box.maxWidth * .9)) - 2 * gap);
    final maxHeight = math.max(1.0, box.maxHeight - (snap ? 16 : 48));
    final widthLimit = snap ? 224.0 : 248.0;
    final maxColumns = math.max(1, ((maxWidth + gap) / (widthLimit + gap)).floor());
    final rows = (count / maxColumns).ceil();
    final columns = _columns = (count / rows).ceil();
    final width = math.min((maxWidth + gap) / columns - gap, snap ? 282.0 : 278.0);
    final height = math.min(maxHeight, math.min(192.0, width * .55 + 36));
    final stride = height + gap;
    final visible = math.min(maxHeight, rows * stride - gap);
    if (visible < rows * stride - gap) _reveal(_selected, columns, stride);
    final grid = SizedBox(
      width: (width + gap) * columns - gap,
      height: visible,
      child: Scroll.sliver(
        controller: _scroll,
        primary: false,
        slivers: [
          SliverList.builder(
            itemCount: rows,
            itemBuilder: (context, row) => Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
              child: Row(
                mainAxisAlignment: .center,
                spacing: gap,
                children: [
                  for (var i = row * columns; i < math.min((row + 1) * columns, count); i++) _card(i, width, height),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return TapRegion(
      onTapOutside: (_) => _dismiss(),
      child: WinFlyoutSurface(
        key: ValueKey(snap ? 'snap-assist' : 'window-switcher'),
        translucent: session.prefs.transparency,
        color: const Color(0xff1e2024),
        tintOpacity: snap ? .76 : .89,
        child: Padding(
          padding: const EdgeInsets.all(gap),
          child: snap ? Center(child: grid) : grid,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_kind == null) return const SizedBox.shrink();
    final rect = _slot?.areaFor(session.workArea);
    final picker = MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: LayoutBuilder(builder: _layout));
    return Stack(
      children: [
        if (rect == null) ...[
          Positioned.fill(
            child: Div(
              style: .new(width: '100%', height: '100%'),
              event: .new(behavior: .opaque, onTap: (_) => _dismiss()),
            ),
          ),
          Center(child: picker),
        ] else
          Positioned.fromRect(rect: rect, child: picker),
      ],
    );
  }
}
