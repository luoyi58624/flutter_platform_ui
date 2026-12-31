import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart' show Div, MenuItem, PointerEventDetails, PopupState, Text;
import 'package:core_widgets/cores.dart' as core show Positioned, Stack;
import 'package:core_widgets/foundation.dart' show Shortcut;
import 'package:core_widgets/style.dart' as core show BoxShadow, LinearGradient, Style;

import '../../app/index.dart';
import '../../components/basic/command/index.dart';
import '../../components/skin/index.dart';
import '../../components/basic/symbol/index.dart';
import '../../menus/index.dart';

part 'host.dart';
part 'snap.dart';
part 'frame.dart';
part 'thumbnail.dart';
part 'workspace.dart';
part 'arrangement.dart';

part 'win7.dart';
part 'win10.dart';

/// 标题栏的几何和底层装饰。不会改变任务栏图标、拖动区域或窗口菜单的行为。
class const WinTitleBarStyle({
  /// 标题栏及窗口命令高度。
  final double height = 30,

  /// 最小化、最大化和关闭命令各自的首选宽度。
  final double buttonWidth = 46,

  /// 经典窗口在标题前保留图标；应用式窗口可以用 caption 放置返回命令。
  final bool showIcon = true,

  /// 允许文档页签等自定义 caption 代替标题文本。任务栏与窗口列表仍显示窗口名。
  /// 标题栏太窄、容不下自定义内容时回退到文本。
  final bool showTitle = true,

  /// 是否显示最小化与最大化命令。仅需关闭按钮的工具对话框可以设为 false。
  final bool showMinMax = true,

  /// 位于标题栏内容之后的非交互背景。启用系统标题强调色时由系统覆盖。
  final Widget? background,
}) {
  /// 适用于 Windows 10 现代应用，默认不显示左上角的小图标。
  const WinTitleBarStyle.modern({Widget? background})
    : this(height: 32, buttonWidth: 40, showIcon: false, background: background);
}

/// 贴靠位置与最小化是两个独立的维度。最小化后还原仍在原来的位置。
enum WinWindowMode {
  normal,
  maximized,
  left,
  right,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  /// 贴靠或最大化后可占用的工作区，普通窗口使用自己的尺寸因此返回 null。
  /// 可用于预览、计算剩余区域以及在奇数像素的屏幕上无缝并排。
  Rect? areaFor(Size size) {
    if (this == .normal) return null;
    final x = (size.width / 2).floorToDouble();
    final y = (size.height / 2).floorToDouble();
    final right = this == .right || this == .topRight || this == .bottomRight;
    final bottom = this == .bottomLeft || this == .bottomRight;
    return Rect.fromLTRB(
      right ? x : 0,
      bottom ? y : 0,
      this == .left || this == .topLeft || this == .bottomLeft ? x : size.width,
      this == .topLeft || this == .topRight ? y : size.height,
    );
  }
}

/// 一块桌面的窗口集合。任务栏顺序按创建时间，绘制顺序独立按前后关系维护。
///
/// 由宿主持有并释放。应用可监听它更新任务栏；连续移动不通知整个应用。
class WinWindowManager extends ChangeNotifier {
  WinWindowManager() {
    _current = WinWorkspace._(this, '');
    _workspaces.add(_current);
  }

  final _tasks = <Object, WinWindow>{};
  final _stack = <WinWindow>[];
  final _history = <WinWindow>[];
  final _workspaces = <WinWorkspace>[];
  late WinWorkspace _current;

  /// 默认只有一个工作区。切换只改变可见性，不重建窗口及其控制器。
  WinWorkspace get currentWorkspace => _current;

  /// 工作区顺序独立于窗口的层叠顺序和激活顺序。
  List<WinWorkspace> get workspaces => UnmodifiableListView(_workspaces);

  /// 新建虚拟桌面。仅需安排窗口时可以先不切换；名字为空时由展示层按位置编号。
  WinWorkspace createWorkspace({String name = '', bool activate = true}) {
    final next = WinWorkspace._(this, name.trim());
    _workspaces.add(next);
    if (activate) {
      _current = next;
      _current._focusNext();
    }
    _changed();
    return next;
  }

  /// 有序的全部窗口，包含最小化的窗口。批量关闭前应先取快照。
  Iterable<WinWindow> get windows => _tasks.values;

  /// 从底层到顶层的实时视图。不因点击桌面而改变。
  List<WinWindow> get stack => UnmodifiableListView(_stack);

  /// 从最近使用到最久未使用的快照，包含其他工作区和最小化的窗口。
  /// 与绘制次序不同，置顶只影响绘制，不会反复排到切换器最前。
  List<WinWindow> get recent => List.unmodifiable(_history);

  /// 当前键盘目标。桌面或任务栏可以在不关闭窗口的情况下取得焦点。
  WinWindow? get active => _current._active;

  /// 是否有一组可由 [toggleDesktop] 恢复的窗口。
  bool get showingDesktop => _current._hidden.isNotEmpty;

  /// 按应用分配的标识查找已存在的窗口。
  WinWindow? operator [](Object id) => _tasks[id];

  /// 打开窗口；相同 [id] 只激活已有实例，不替换其中的编辑状态。
  ///
  /// [caption] 在图标与标题之间，可放快捷命令。[canClose] 返回 false 可拦截关闭，
  /// 例如先显示保存确认。[onClosed] 在移出窗口集合后调用。
  WinWindow open({
    required Object id,
    required String title,
    required Widget child,
    Widget? icon,
    Widget? caption,
    WinTitleBarStyle titleBar = const WinTitleBarStyle(),
    Size size = const Size(850, 560),
    Size minimumSize = const Size(280, 140),
    Offset? position,
    WinWindowMode mode = .normal,
    bool resizable = true,
    bool alwaysOnTop = false,
    bool Function()? canClose,
    VoidCallback? onClosed,
  }) {
    final existing = this[id];
    if (existing != null) {
      existing.activate();
      return existing;
    }
    assert(size.isFinite && !size.isEmpty);
    assert(
      titleBar.height > 0 && titleBar.height.isFinite && titleBar.buttonWidth > 0 && titleBar.buttonWidth.isFinite,
    );
    assert(minimumSize.isFinite && !minimumSize.isEmpty);
    assert(position == null || position.isFinite);
    final window = WinWindow._(
      manager: this,
      workspace: _current,
      id: id,
      title: title,
      child: child,
      icon: icon,
      caption: caption,
      titleBar: titleBar,
      size: size,
      minimumSize: minimumSize,
      position: position == null ? null : (origin: position, draggedIn: null),
      mode: resizable ? mode : .normal,
      resizable: resizable,
      alwaysOnTop: alwaysOnTop,
      canClose: canClose,
      onClosed: onClosed,
      cascade: (_workspaces.length == 1 ? _tasks.length : _current.windows.length) % 6,
    );
    _tasks[id] = window;
    _activate(window);
    _changed();
    return window;
  }

  /// 将焦点还给桌面，不改变窗口次序或最小化状态。
  void deactivate() {
    if (active == null) return;
    _current._active = null;
    _changed();
  }

  /// 只收起当前可见的窗口。再次触发时不恢复之前就已最小化的窗口。
  void toggleDesktop() {
    final hidden = _current._hidden;
    if (hidden.isEmpty) {
      hidden.addAll(_stack.where((w) => w.visible));
      if (hidden.isEmpty) return;
      for (final window in hidden) {
        window._minimized = true;
      }
      _current._active = null;
      for (final other in _workspaces) {
        if (other._active?.minimized == true) other._focusNext();
      }
    } else {
      for (final window in hidden) {
        window._minimized = false;
      }
      hidden.clear();
      _current._focusNext();
    }
    _changed();
  }

  void _activate(WinWindow w) {
    // 切换到另一个工作区的窗口与唤回最小化窗口是同一次激活，只通知一次。
    if (!w.onCurrentWorkspace) _current = w.workspace;
    _current._hidden.clear();
    if (w._minimized && w.onEveryWorkspace) {
      for (final space in _workspaces) {
        space._hidden.remove(w);
      }
    }
    w._minimized = false;
    _current._active = w;
    _raise(w);
  }

  void _raise(WinWindow w) {
    _stack.remove(w);
    // 置顶组内部仍然按激活先后排序，普通窗口绝不越过该组。
    final index = w.alwaysOnTop ? -1 : _stack.indexWhere((other) => other.alwaysOnTop);
    _stack.insert(index < 0 ? _stack.length : index, w);
  }

  /// 窗口移走、取消跨桌面固定或关闭后，不能在旧桌面留下还原记录或失效焦点。
  void _reconcile(WinWindow w) {
    for (final space in _workspaces) {
      final removed = !space.contains(w);
      if (removed) {
        space._hidden.remove(w);
        space._undo.remove(w);
      }
      if (space._active == w && (removed || w.minimized)) space._focusNext();
    }
  }

  void _changed() {
    final current = active;
    if (current != null && current != _history.firstOrNull) {
      _history.remove(current);
      _history.insert(0, current);
    }
    notifyListeners();
  }

  void _remove(WinWindow w) {
    _stack.remove(w);
    _history.remove(w);
    _tasks.remove(w.id);
    _reconcile(w);
    _changed();
    w._onClosed?.call();
  }

  @override
  void dispose() {
    _tasks.clear();
    _stack.clear();
    _history.clear();
    for (final space in _workspaces) {
      space._active = null;
      space._hidden.clear();
      space._undo.clear();
      space._closed = true;
    }
    _workspaces.clear();
    super.dispose();
  }
}

/// 只有手动拖放才允许把部分窗体留在屏外。记录当时的工作区，缩屏时能找回整个窗口。
typedef _WindowPosition = ({Offset origin, Size? draggedIn});

/// [WinWindowManager.open] 返回的窗口句柄。窗口被关闭后，旧句柄的操作不影响同名新窗口。
class WinWindow {
  WinWindow._({
    required this.manager,
    required this._workspace,
    required this.id,
    required this._title,
    required this.child,
    required this.icon,
    required this.caption,
    required this.titleBar,
    required this._size,
    required this.minimumSize,
    required this._position,
    required this._mode,
    required this.resizable,
    required this._alwaysOnTop,
    required this._canClose,
    required this._onClosed,
    required this._cascade,
  });

  /// 在窗口内容里取得当前句柄；组件也可在窗口外使用时返回 null。
  static WinWindow? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Scope>()?.window;

  /// 查找所属窗口。不应在 [WinWindowHost] 外调用。
  static WinWindow of(BuildContext context) {
    final window = maybeOf(context);
    if (window == null) throw FlutterError('WinWindow.of 需要在窗口内容内调用。');
    return window;
  }

  final WinWindowManager manager;
  WinWorkspace _workspace;
  bool _everywhere = false;
  final Object id;
  final Widget child;
  final Widget? caption;
  final Widget? icon;
  final WinTitleBarStyle titleBar;
  final Size minimumSize;
  final bool resizable;
  final bool Function()? _canClose;
  final VoidCallback? _onClosed;
  final int _cascade;
  final _previewKey = GlobalKey();
  Size _size;
  _WindowPosition? _position;
  String _title;
  bool _alwaysOnTop;
  bool _minimized = false;
  WinWindowMode _mode;

  bool get closed => manager[id] != this;
  bool get active => manager.active == this;
  bool get minimized => _minimized;
  WinWindowMode get mode => _mode;
  bool get maximized => mode == .maximized;
  String get title => _title;
  bool get alwaysOnTop => _alwaysOnTop;

  /// 主工作区。窗口被固定到全部工作区时仍保留原来的归属。
  WinWorkspace get workspace => _workspace;
  bool get onCurrentWorkspace => _everywhere || _workspace == manager.currentWorkspace;

  /// 此刻可绘制和交互。与 [minimized] 不同，也考虑当前虚拟桌面。
  bool get visible => onCurrentWorkspace && !minimized && !closed;

  /// 是否在所有工作区共享一个窗口。关闭共享时留在当前工作区。
  bool get onEveryWorkspace => _everywhere;
  set onEveryWorkspace(bool value) {
    if (closed || value == _everywhere) return;
    _everywhere = value;
    if (!value) _workspace = manager.currentWorkspace;
    manager._reconcile(this);
    manager.currentWorkspace._raiseActive();
    manager._changed();
  }

  /// 移到指定工作区并取消跨桌面固定，不激活目标、不中断子树，也不丢失最小化和贴靠状态。
  /// 返回 false 表示句柄已失效、不是同一个管理器或位置没有变化。
  bool moveTo(WinWorkspace target) {
    if (closed || target.manager != manager || target.closed || (target == _workspace && !_everywhere)) return false;
    _everywhere = false;
    _workspace = target;
    manager._reconcile(this);
    if (target.active) target._raiseActive();
    manager._changed();
    return true;
  }

  /// 取本窗口最后绘制的一帧（含标题栏），不含上层其他窗口、弹出菜单或宿主桌面。
  /// 未挂载、尚未绘制或已关闭时返回 null；最小化不会为截图唤醒窗口。
  /// 最长边限制为 [maxDimension] 个像素且不放大，使用完请调用图像的 dispose。
  ui.Image? snapshot({double maxDimension = 2560}) {
    if (closed || !maxDimension.isFinite || maxDimension < 1) return null;
    final box = _previewKey.currentContext?.findRenderObject();
    return box is _PreviewBox ? box.capture(maxDimension) : null;
  }

  /// 例如切换文件夹后同步任务栏与标题栏。
  set title(String value) {
    if (closed || value == _title) return;
    _title = value;
    manager._changed();
  }

  /// 更新置顶组，窗口最小化时保留该状态，不强制弹回。
  set alwaysOnTop(bool value) {
    if (closed || value == _alwaysOnTop) return;
    _alwaysOnTop = value;
    if (visible) {
      manager._activate(this);
    } else {
      manager._stack.remove(this);
      manager._stack.insert(value ? manager._stack.length : 0, this);
    }
    manager._changed();
  }

  /// 获得焦点并移动到同组最前。恢复最小化时保留原有贴靠状态。
  void activate() {
    if (closed || active) return;
    manager._activate(this);
    manager._changed();
  }

  /// 最小化，不销毁窗口子树。
  void minimize() {
    if (closed || minimized) return;
    _minimized = true;
    manager._reconcile(this);
    manager._changed();
  }

  /// 最小化时仅唤回；否则返回贴靠或最大化之前的位置。
  void restore() {
    if (minimized) {
      activate();
    } else {
      arrange(.normal);
    }
  }

  /// 最大化至 [WinWindowHost] 的完整工作区，不覆盖外部任务栏。
  void maximize() => arrange(.maximized);

  /// 不修改上次普通窗口的大小和位置。
  void arrange(WinWindowMode value) {
    if (closed || !resizable && value != .normal || value == mode && active) return;
    manager._activate(this);
    if (value != mode) _forgetPlacement();
    _mode = value;
    manager._changed();
  }

  /// 以工作区左上角为原点移动并缩放普通窗口。最终显示范围由 [boundsFor] 约束。
  void setBounds(Rect rect) => _setBounds(rect);

  void _setBounds(Rect rect, {Size? draggedIn, bool resize = true}) {
    if (closed || !rect.isFinite || rect.isEmpty) return;
    final position = (origin: rect.topLeft, draggedIn: draggedIn);
    final size = resize && resizable ? rect.size : _size;
    // 即使矩形相同，手动定位也要撤销批量排列记录，并区分允许越界的拖放位置。
    final removed = _forgetPlacement();
    if (!removed && _mode == .normal && _position == position && _size == size) return;
    _mode = .normal;
    _position = position;
    _size = size;
    manager._changed();
  }

  // 手动移动、主动贴靠或在另一桌面排列共享窗口后，不能用过期的快照把它拉回原位。
  bool _forgetPlacement() {
    var removed = false;
    for (final space in manager._workspaces) {
      if (space._undo.remove(this) != null) removed = true;
    }
    return removed;
  }

  /// 关闭成功返回 true；[force] 仅用于应用明确允许忽略关闭拦截时。
  bool close({bool force = false}) {
    if (closed || (!force && _canClose?.call() == false)) return false;
    if (!closed) manager._remove(this);
    return true;
  }

  /// 工作区相对坐标。手动拖放的普通窗口可部分越界；工作区临时缩小不会覆盖保存的位置和尺寸。
  Rect boundsFor(Size area) => mode.areaFor(area) ?? _normalBounds(area);

  Rect _normalBounds(Size area) {
    final size = Size(
      math.min(math.max(_size.width, minimumSize.width), area.width),
      math.min(math.max(_size.height, minimumSize.height), area.height),
    );
    final dx = area.width - size.width, dy = area.height - size.height;
    final pos = _position?.origin ?? Offset(dx / 2 + _cascade * 26, dy * .41 + _cascade * 26);
    if (_position?.draggedIn case final saved?) {
      return Offset(
            area.width < saved.width ? pos.dx.clamp(0, dx) : pos.dx,
            area.height < saved.height ? pos.dy.clamp(0, dy) : pos.dy,
          ) &
          size;
    }
    return Offset(pos.dx.roundToDouble().clamp(0, dx), pos.dy.roundToDouble().clamp(0, dy)) & size;
  }
}
