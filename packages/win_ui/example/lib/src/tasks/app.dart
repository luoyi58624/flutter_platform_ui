import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/catalog.dart';
import '../desktop/device.dart';
import '../desktop/session.dart';
import '../files/commands.dart';
import '../files/store.dart';
import 'catalog.dart';
import 'model.dart';
import 'system.dart';

part 'actions.dart';
part 'grid.dart';
part 'pages.dart';
part 'performance.dart';
part 'properties.dart';

/// 任务管理器窗口。命令只作用于本次桌面的窗口、启动偏好与模拟服务。
class const TasksApp({super.key, required final AppInstance instance, required final TaskMonitor monitor})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) {
    final monitor = TaskMonitor(session);
    return WindowContent(
      child: TasksApp(instance: instance, monitor: monitor),
      onClosed: monitor.dispose,
    );
  }

  @override
  State<TasksApp> createState() => _TaskState();
}

class _TaskState extends State<TasksApp> {
  TaskMonitor get monitor => widget.monitor;
  DesktopSession get session => monitor.session;
  WinWindow get window => widget.instance.window;
  bool get dark => session.prefs.dark;
  Color get paper => Color(dark ? 0xff292929 : 0xffffffff);
  Color get ink => session.prefs.foreground;
  Color get muted => Color(dark ? 0xffaeaeae : 0xff616161);
  Color get edge => Color(dark ? 0xff494949 : 0xffd9d9d9);
  Color get link => Color(dark ? 0xff74c5ff : 0xff0066b4);

  final _popup = GlobalKey<PopupState>();
  final _gridKey = GlobalKey<_GridState>();
  final _compactScroll = ScrollController();
  Object? _quickSelected;
  final _root = FocusNode(debugLabel: '任务管理器');
  final _views = {for (final p in TaskPage.values) p: _PageState()};
  _PageState get view => _views[page]!;
  _Sheet? _sheet;
  _Line? get selected => _sheet?.byId(view.selected);
  TaskPage page = TaskPage.processes;
  Rate rate = Rate.normal;
  Resource resource = Resource.cpu;
  _Field? extraResource;
  bool grouped = true, compact = false, showPublisher = true, showGraphs = true;
  bool logicalCores = false, kernelTime = false, summary = false;
  bool minimizeOnSwitch = true;
  final expanded = <Object>{};
  final folded = <TaskGroup>{};
  final hidden = <_Field>{.pid, .gpu, .engine};
  final detailFields = {..._Pages._defaultDetails};
  final percent = <_Field>{};
  int? _revealAfter;
  Rect? _beforeCompact;
  WinWindowMode? _oldMode;
  Timer? _sampler;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    monitor.addListener(_refresh);
    widget.instance.route.addListener(_route);
    page = _routePage() ?? page;
    if (_routedPid case final pid?) {
      view.selected = pid;
      widget.instance.route.value = null;
    }
  }

  /// 通过进程标识定位，不能按名称或表格行号定位同一应用的多个窗口。
  int? get _routedPid {
    final name = widget.instance.route.value;
    if (name == null || !name.startsWith('pid:')) return null;
    final pid = int.tryParse(name.substring(4));
    return monitor.processes.any((p) => p.pid == pid) ? pid : null;
  }

  TaskPage? _routePage() {
    final name = widget.instance.route.value;
    if (name == null) return null;
    if (_routedPid != null) return .details;
    final device = Resource.values.where((item) => item.name == name).firstOrNull;
    if (device != null) {
      resource = device;
      return .performance;
    }
    return TaskPage.values.where((p) => p.name == name).firstOrNull;
  }

  void _route() {
    final target = _routePage();
    if (target == null) return;
    if (compact) _switchCompact();
    _show(target, id: _routedPid);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    DesktopSession.of(context);
    WinWindow.of(context);
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible != _visible) {
      _visible = visible;
      _clock();
    }
  }

  @override
  void dispose() {
    _sampler?.cancel();
    widget.instance.route.removeListener(_route);
    monitor.removeListener(_refresh);
    _root.dispose();
    _compactScroll.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted && !window.closed) setState(() {});
  }

  void update(VoidCallback change) {
    if (mounted && !window.closed) setState(change);
  }

  /// 切换页面不重启采样。最小化和暂停后没有周期性唤醒，手动刷新仍可用。
  void _clock() {
    _sampler?.cancel();
    _sampler = null;
    if (!_visible || compact || rate == Rate.paused || window.closed) return;
    _sampler = Timer.periodic(Duration(milliseconds: rate.milliseconds), (_) {
      if (window.visible && _popup.currentState?.isOpen != true) monitor.sample(rate);
    });
  }

  void _setRate(Rate next) {
    update(() => rate = next);
    _clock();
  }

  void _switchCompact() {
    final area = session.workArea;
    if (!compact) {
      _oldMode = window.mode;
      final old = window.boundsFor(area);
      _beforeCompact = old;
      window.setBounds(Rect.fromLTWH(old.left, old.top, 354, 366));
      _views[TaskPage.processes]!.selected = null;
    } else {
      if (_beforeCompact case final old?) window.setBounds(old);
      if (_oldMode case final mode? when mode != .normal) window.arrange(mode);
    }
    update(() {
      compact = !compact;
      summary = false;
    });
    _clock();
  }

  void _show(TaskPage next, {Object? id}) {
    _popup.currentState?.close();
    if (widget.instance.route.value != null) widget.instance.route.value = null;
    update(() {
      page = next;
      summary = false;
      if (id != null) view.selected = id;
      _revealAfter = null;
    });
    if (id != null) _reveal(id);
  }

  void _reveal(Object id) {
    final ticket = (_revealAfter ?? 0) + 1;
    _revealAfter = ticket;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || window.closed || ticket != _revealAfter || view.selected != id) return;
      _gridKey.currentState?.reveal(id);
    });
  }

  void _choose(Object id) {
    if (view.selected == id) return;
    update(() => view.selected = id);
  }

  void _toggle(Object id) {
    update(() {
      if (id is TaskGroup) {
        if (!folded.add(id)) folded.remove(id);
      } else if (!expanded.add(id)) {
        expanded.remove(id);
      }
      view.selected = id;
    });
  }

  void _expandAll(bool show) {
    update(() {
      if (show) {
        folded.clear();
        expanded.addAll([for (final app in monitor.apps) app.id, _User.current]);
      } else {
        expanded.clear();
      }
    });
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !window.active || _popup.currentState?.isOpen == true) return .ignored;
    final key = event.logicalKey;
    final mods = HardwareKeyboard.instance;
    if (mods.isControlPressed && key == LogicalKeyboardKey.tab && !compact) {
      final next = (page.index + (mods.isShiftPressed ? -1 : 1)) % TaskPage.values.length;
      _show(TaskPage.values[next]);
    } else if (mods.isAltPressed && key == LogicalKeyboardKey.keyD) {
      _switchCompact();
    } else if (mods.isAltPressed && key == LogicalKeyboardKey.keyE) {
      _primary();
    } else if (key == LogicalKeyboardKey.f5) {
      monitor.sample(rate, manual: true);
    } else if (key == LogicalKeyboardKey.escape && summary) {
      update(() => summary = false);
    } else if (key == LogicalKeyboardKey.delete && (compact || page == .processes || page == .details)) {
      _primary();
    } else if (key == LogicalKeyboardKey.enter && selected != null && _gridKey.currentState?.focused == true) {
      _activate(selected!);
    } else if ((key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) &&
        !mods.isMetaPressed &&
        !mods.isAltPressed) {
      return _gridKey.currentState?.moveInGroup(key) ?? .ignored;
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final active = WinWindow.of(context).active;
    final scaler = MediaQuery.textScalerOf(context);
    final height = math.max(47.0, scaler.scale(12) * 1.4 + 23);
    final performance = !compact && page == .performance;
    _sheet = performance || compact ? null : _project();
    Widget body;
    if (compact) {
      body = _compactBody();
    } else if (performance) {
      body = _Performance(owner: this);
    } else {
      body = WinContextMenu(
        popupKey: _popup,
        triggers: const {.longPress},
        getItems: () => _actions(selected),
        child: LayoutBuilder(
          builder: (_, bounds) {
            final short = bounds.maxHeight < 92 + scaler.scale(54);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!short) ..._intro(),
                Expanded(
                  child: _TaskGrid(
                    key: _gridKey,
                    owner: this,
                    sheet: _sheet!,
                    active: active,
                    dense: short,
                    viewportWidth: bounds.maxWidth,
                    scale: math.max(1, scaler.scale(12) / 12),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }
    return DefaultTextStyle(
      style: DefaultTextStyle.of(context).style
          .copyWith(fontSize: 13, height: 1.3, color: ink, leadingDistribution: TextLeadingDistribution.even),
      child: Focus(
        focusNode: _root,
        canRequestFocus: false,
        onKeyEvent: _keys,
        child: ColoredBox(
          color: paper,
          child: LayoutBuilder(
            builder: (context, box) {
              final short = box.maxHeight < 210 * scaler.scale(12) / 12;
              final bar = !compact && !summary;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (bar) ...[
                    if (!short || box.maxHeight >= 148 + scaler.scale(51))
                      SizedBox(
                        height: math.max(22, scaler.scale(13) * 1.3 + 4),
                        child: WinMenuBar(globalShortcuts: active, compact: true, items: _menus()),
                      ),
                    WinTabs<TaskPage>(
                      value: page,
                      onChanged: _show,
                      tabs: [
                        for (final tab in TaskPage.values)
                          TabItem(
                            value: tab,
                            label: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                tab.title,
                                key: ValueKey('tab-${tab.name}'),
                                style: TextStyle(color: ink, fontSize: 13, height: 1.25),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (!short && (page == .processes || page == .startup || page == .details || page == .services))
                      const SizedBox(height: 12),
                  ],
                  Expanded(child: body),
                  if (!summary) _footer(height, box.maxWidth),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
