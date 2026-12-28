import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../host/control.dart';
import '../host/machine.dart';
import 'app_drag.dart';
import 'catalog.dart';
import 'clock.dart';
import 'preferences.dart';
import 'session.dart';

/// 任务栏应用顺序由“固定项 + 其余运行项”得出，不跟随前台窗口跳动。
class DesktopTaskbar extends StatefulWidget {
  const DesktopTaskbar({super.key, required this.lanes, required this.background, required this.onMenuChanged});
  final int lanes;
  final Widget background;
  final ValueChanged<bool> onMenuChanged;
  @override
  State<DesktopTaskbar> createState() => _BarState();
}

class _BarState extends State<DesktopTaskbar> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  bool get vertical => prefs.taskbarEdge.vertical;
  ShellPanel get panel => session.panel.value;
  DeskApp? _pointed;
  bool _start = false;
  bool _corner = false;
  final _scroll = ScrollDriver();
  final _anchors = <DeskApp, GlobalKey>{};
  (WinWindow?, WinTaskbarEdge, int)? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<MenuItem> _menu() {
    if (_corner) {
      return [
        MenuItem(
          title: session.windows.showingDesktop ? '显示打开的窗口(W)' : '显示桌面(M)',
          onPressed: session.windows.toggleDesktop,
        ),
        MenuItem(
          title: '查看桌面(P)',
          selected: prefs.peekDesktop,
          onPressed: () => prefs.update((p) => p.peekDesktop = !p.peekDesktop),
        ),
      ];
    }
    if (_start) {
      return [
        MenuItem(
          title: '应用和功能(F)',
          onPressed: () => session.launch(.settings, page: 'apps'),
        ),
        MenuItem(
          title: '系统(Y)',
          onPressed: () => session.launch(.settings, page: 'about'),
        ),
        MenuItem(
          title: '网络连接(W)',
          onPressed: () => session.launch(.settings, page: 'network'),
        ),
        MenuItem(title: '命令提示符(C)', onPressed: () => session.launch(.terminal, newWindow: true)),
        const MenuItem.divider(),
        MenuItem(title: '任务管理器(T)', onPressed: () => session.launch(.tasks)),
        MenuItem(title: '设置(N)', onPressed: () => session.launch(.settings)),
        MenuItem(title: '文件资源管理器(E)', onPressed: () => session.launch(.explorer, newWindow: true)),
        MenuItem(title: '搜索(S)', onPressed: () => session.show(.search)),
        MenuItem(title: '运行(R)', onPressed: () => session.launch(.run)),
        const MenuItem.divider(),
        MenuItem(title: '桌面(D)', onPressed: session.windows.toggleDesktop),
      ];
    }
    final app = _pointed;
    if (app != null) {
      final pinned = prefs.pinnedTasks.contains(app);
      final windows = session.taskGroup(app).toList();
      return [
        if (app == .explorer && session.useHost) ...[
          const MenuItem.group(title: '本机位置'),
          for (final place in HostPlace.values)
            MenuItem(
              title: place.title,
              leading: ShellIcon(place.name, size: 16),
              onPressed: () => session.openPlace(place),
            ),
          const MenuItem.divider(),
        ] else if (app == .explorer) ...[
          const MenuItem.group(title: '已固定'),
          for (final folder in session.files.pinned)
            MenuItem(title: folder.name, leading: ShellIcon.entry(folder), onPressed: () => session.openEntry(folder)),
          const MenuItem.divider(),
        ],
        if (app == .notepad && prefs.showRecent && session.files.recent.isNotEmpty) ...[
          const MenuItem.group(title: '最近'),
          for (final file in session.files.recent.take(5))
            MenuItem(title: file.name, leading: ShellIcon.entry(file), onPressed: () => session.openEntry(file)),
          const MenuItem.divider(),
        ],
        MenuItem(title: app.title, leading: app.icon(16), onPressed: () => session.launch(app, newWindow: true)),
        MenuItem(
          title: pinned ? '从任务栏取消固定' : '固定到任务栏',
          leading: WinIcon(pinned ? .unpin : .pin),
          onPressed: () => prefs.pinTask(app, !pinned),
        ),
        if (windows.isNotEmpty)
          MenuItem(
            title: windows.length == 1 ? '关闭窗口' : '关闭所有窗口',
            leading: const WinIcon(.close),
            onPressed: () {
              for (final instance in windows) {
                if (!instance.window.close()) break;
              }
            },
          ),
      ];
    }
    final workspace = session.windows.currentWorkspace;
    return [
      MenuItem(
        title: '搜索(S)',
        children: [
          for (final (mode, title) in const [
            (SearchButton.hidden, '隐藏(H)'),
            (SearchButton.icon, '显示搜索图标(W)'),
            (SearchButton.box, '显示搜索框(B)'),
          ])
            MenuItem(
              title: title,
              selected: prefs.searchButton == mode,
              onPressed: () => prefs.update((p) => p.searchButton = mode),
            ),
        ],
      ),
      MenuItem(
        title: '显示“任务视图”按钮(V)',
        selected: prefs.showTaskView,
        onPressed: () => prefs.update((p) => p.showTaskView = !p.showTaskView),
      ),
      const MenuItem.divider(),
      for (final (layout, label) in const [
        (WinWindowLayout.cascade, '层叠窗口(D)'),
        (WinWindowLayout.stacked, '显示堆叠的窗口(E)'),
        (WinWindowLayout.sideBySide, '并排显示窗口(I)'),
      ])
        MenuItem(
          title: label,
          disabled: !workspace.canArrange(layout, session.workArea),
          onPressed: () => workspace.arrange(layout, session.workArea),
        ),
      if (workspace.lastLayout case final layout?)
        MenuItem(
          title: switch (layout) {
            .cascade => '撤销层叠(U)',
            .stacked => '撤销堆叠(U)',
            .sideBySide => '撤销并排显示(U)',
          },
          onPressed: workspace.undoArrangement,
        ),
      MenuItem(
        title: session.windows.showingDesktop ? '显示打开的窗口(W)' : '显示桌面(M)',
        onPressed: session.windows.toggleDesktop,
      ),
      const MenuItem.divider(),
      MenuItem(title: '任务管理器(K)', onPressed: () => session.launch(.tasks)),
      if (session.machine != null)
        MenuItem(
          title: session.machine is MachineControl ? '本机资源管理器和任务管理器' : '本机数据（只读）',
          selected: session.useHost,
          onPressed: session.toggleHost,
        ),
      const MenuItem.divider(),
      MenuItem(
        title: '锁定任务栏(L)',
        selected: prefs.lockTaskbar,
        onPressed: () => prefs.update((p) => p.lockTaskbar = !p.lockTaskbar),
      ),
      MenuItem(
        title: '任务栏设置(T)',
        leading: const WinIcon(.settings),
        onPressed: () => session.launch(.settings, page: 'taskbar'),
      ),
    ];
  }

  Widget _leading(double width) {
    final compact = prefs.compactTaskbar;
    final showSearch = prefs.searchButton != .hidden && width >= 365;
    final expanded = !vertical && widget.lanes == 1 && showSearch && prefs.searchButton == .box && width >= 930;
    return Flex(
      direction: prefs.taskbarEdge.axis,
      crossAxisAlignment: .stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Div(
          event: .new(onPointerEnter: (_) => _start = true, onPointerExit: (_) => _start = false),
          child: Div(
            event: .new(behavior: .deferToChild, onPointerDown: (_) => _start = true),
            child: WinTaskButton(
              key: const ValueKey('start'),
              label: '开始',
              active: panel == .start,
              width: width < 420 ? 38 : 48,
              onPressed: () => session.toggle(.start),
              child: WinIcon(.windows, size: compact ? 16 : 18),
            ),
          ),
        ),
        if (showSearch)
          WinTaskButton(
            key: const ValueKey('search'),
            label: '搜索',
            active: panel == .search,
            width: expanded
                ? 288
                : compact
                ? 40
                : 48,
            onPressed: () => session.toggle(.search),
            child: !expanded
                ? const WinIcon(.search, size: 18)
                : SizedBox(
                    height: prefs.barHeight,
                    width: 288,
                    child: Div(
                      style: .new(bgColor: const .new(0xfff7f7f7)),
                      child: Row(
                        children: [
                          const SizedBox(width: 14),
                          const WinIcon(.search, size: 16, color: Color(0xff303030)),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Text(
                              '在这里输入你要搜索的内容',
                              style: .new(fontSize: 14, color: .new(0xff535353), maxLines: 1, textOverflow: .ellipsis),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        if (width > 560 && prefs.showTaskView)
          WinTaskButton(
            key: const ValueKey('task-view'),
            label: '任务视图',
            active: panel == .taskView,
            width: compact ? 40 : 48,
            onPressed: () => session.toggle(.taskView),
            child: const WinIcon(.taskView, size: 19),
          ),
      ],
    );
  }

  /// 只在切换前台应用或改变方向时揭示图标。被动采样、时钟跳动和手动翻页都不抢滚动位置。
  void _revealCurrent() {
    final active = session.windows.active;
    final state = (active, prefs.taskbarEdge, widget.lanes);
    if (_shown == state) return;
    _shown = state;
    if (active?.id case final AppInstance instance) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _shown != state || !_scroll.attached) return;
        final render = _anchors[instance.app]?.currentContext?.findRenderObject();
        if (render == null || !render.attached) return;
        render.showOnScreen();
      });
    }
  }

  Widget _drop(DeskApp? target, Widget child) => DragTarget<AppLink>(
    key: target == null ? null : _anchors.putIfAbsent(target, GlobalKey.new),
    onWillAcceptWithDetails: (d) => d.data.app != target || !d.data.fromTaskbar && !prefs.pinnedTasks.contains(target),
    onAcceptWithDetails: (d) {
      if (session.draggingApp.value == d.data.app) {
        session.reorderTask(d.data.app, target: target, pin: !d.data.fromTaskbar);
      }
    },
    builder: (context, items, _) => Stack(
      fit: .passthrough,
      children: [
        child,
        if (items.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: Div(
                style: .new(
                  bgColor: prefs.accent.withValues(alpha: .28),
                  border: .all(borderColor: prefs.shellInk),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _task(DeskApp app, double width) {
    final running = session.taskGroup(app).toList();
    final active = running.any((i) => i.window.active) && panel == .none;
    return Builder(
      key: ValueKey('task-${app.name}'),
      builder: (context) {
        double center() {
          final box = context.findRenderObject()! as RenderBox;
          final local = box.localToGlobal(box.size.center(Offset.zero), ancestor: this.context.findRenderObject());
          return vertical ? local.dy : local.dx;
        }

        void click() {
          final keyboard = HardwareKeyboard.instance;
          session.pressTask(
            app,
            previewAt: keyboard.isControlPressed ? null : center(),
            newWindow: keyboard.isShiftPressed,
          );
        }

        return Div(
          event: .new(
            onPointerEnter: (_) {
              _pointed = app;
              if (running.isNotEmpty) session.hoverTask(app, center());
            },
            onPointerExit: (_) {
              _pointed = null;
              session.leaveTask();
            },
          ),
          child: Div(
            event: .new(
              behavior: .deferToChild,
              onPointerDown: (event) {
                _pointed = app;
                if (event.buttons == kMiddleMouseButton) session.launch(app, newWindow: true);
              },
            ),
            child: _drop(
              app,
              AppDrag(
                app: app,
                fromTaskbar: true,
                child: WinTaskButton(
                  label: app.title,
                  tooltip: running.isEmpty,
                  active: active,
                  running: running.isNotEmpty,
                  grouped: running.length > 1,
                  width: width,
                  indicator: prefs.useDarkShell ? Color.lerp(prefs.accent, const Color(0xffffffff), .48) : prefs.accent,
                  onPressed: click,
                  child: app.icon(prefs.compactTaskbar ? 18 : 24),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tray(double length) {
    final small = length < 700;
    final tiny = length < 500;
    final narrow = length < 365;
    final compact = prefs.compactTaskbar;
    final edge = prefs.taskbarEdge;
    final breadth = edge.thickness(compact: compact) * widget.lanes;
    Widget action(ShellPanel id, String name, Widget icon, {double width = 24}) => WinTaskButton(
      key: ValueKey('tray-${id.name}'),
      label: name,
      active: panel == id,
      width: width,
      onPressed: () => session.toggle(id),
      child: icon,
    );
    final sound = prefs.muted || prefs.volume == 0;
    final clockWidth = vertical
        ? breadth
        : prefs.hour24 && !prefs.seconds
        ? 72.0
        : 100.0;
    final symbols = [
      if (!narrow)
        action(
          .tray,
          '显示隐藏的图标',
          WinIcon(switch (edge) {
            .left => .right,
            .right => .left,
            .top => .down,
            .bottom => .up,
          }, size: 14),
        ),
      if (!tiny && prefs.showNetworkStatus)
        action(
          .network,
          prefs.network ?? '未连接',
          WinIcon(
            prefs.airplane
                ? .airplane
                : prefs.wifi
                ? .wifi
                : .globe,
            size: 16,
          ),
        ),
      if (!tiny && prefs.showBattery) action(.battery, '电量 86%', const WinIcon(.battery, size: 17)),
      if (!tiny && prefs.showVolume)
        Div(
          event: .new(
            behavior: .deferToChild,
            onPointerSignal: (e) {
              final event = e.pointerEvent;
              if (event is PointerScrollEvent) {
                prefs.update((p) {
                  p.muted = false;
                  p.volume = (p.volume - event.scrollDelta.dy.sign * 2).clamp(0, 100);
                });
              }
            },
          ),
          child: action(
            .volume,
            sound ? '扬声器: 已静音' : '扬声器: ${prefs.volume.round()}%',
            WinIcon(sound ? .mute : .volume, size: 16),
          ),
        ),
      if (!small) action(.language, '输入法', Text(prefs.englishInput ? '英' : '中', style: .new(fontSize: 14)), width: 30),
    ];
    final divider = BorderSide(borderColor: prefs.shellInk.withValues(alpha: .3));
    return Flex(
      direction: edge.axis,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: .stretch,
      children: [
        if (vertical)
          Wrap(
            alignment: .center,
            children: [for (final icon in symbols) SizedBox(width: 26, height: 26, child: icon)],
          )
        else
          ...symbols,
        if (prefs.showClock && (vertical || length >= 280))
          ShellClock(
            seconds: prefs.seconds,
            builder: (time) {
              final style = const Style(fontSize: 12, lineHeight: 1.35);
              final tall = !vertical && widget.lanes > 1;
              return action(
                .clock,
                ShellClock.longDate(time),
                SizedBox(
                  width: clockWidth - 6,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ShellClock.time(time, seconds: prefs.seconds, hour24: prefs.hour24),
                          style: style,
                        ),
                        if (tall) Text(ShellClock.days[time.weekday - 1], style: style),
                        if ((tall || !compact && !narrow) && prefs.showDate)
                          Text(ShellClock.date(time, separator: prefs.dateSeparator), style: style),
                      ],
                    ),
                  ),
                ),
                width: clockWidth,
              );
            },
          ),
        if (!narrow)
          action(
            .notifications,
            '操作中心',
            Stack(
              clipBehavior: Clip.none,
              children: [
                const WinIcon(.message, size: 17),
                if (prefs.showMessageCount && session.alerts.value.isNotEmpty)
                  Positioned(
                    right: -5,
                    bottom: -4,
                    child: SizedBox(
                      width: 18,
                      height: 14,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: WinBadge(count: session.alerts.value.length),
                      ),
                    ),
                  ),
              ],
            ),
            width: 42,
          ),
        SizedBox(
          height: vertical ? 6 : null,
          width: vertical ? null : 6,
          child: Div(
            event: .new(
              onPointerEnter: (_) {
                _corner = true;
                session.beginPeek();
              },
              onPointerExit: (_) {
                _corner = false;
                session.endPeek();
              },
            ),
            child: Div(
              event: .new(
                behavior: .deferToChild,
                onPointerDown: (_) {
                  _corner = true;
                  session.endPeek();
                },
              ),
              child: WinTaskButton(
                key: const ValueKey('show-desktop'),
                label: '显示桌面',
                width: vertical ? breadth : 6,
                onPressed: () {
                  session.dismiss();
                  session.windows.toggleDesktop();
                },
                child: Div(
                  style: .new(
                    border: vertical ? .only(borderTop: divider) : .only(borderLeft: divider),
                  ),
                  child: SizedBox(width: vertical ? breadth : 6, height: vertical ? 6 : breadth),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([session.windows, session.panel, session.alerts]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final width = vertical ? constraints.maxHeight : constraints.maxWidth;
          final apps = session.taskbarApps;
          _revealCurrent();
          final buttonWidth = width < 500
              ? 36.0
              : prefs.compactTaskbar
              ? 40.0
              : 48.0;
          return WinContextMenu(
            getItems: _menu,
            onOpenChanged: (open) {
              if (open) session.dismiss();
              widget.onMenuChanged(open);
            },
            child: WinTaskbar(
              edge: prefs.taskbarEdge,
              lanes: widget.lanes,
              background: _drop(null, widget.background),
              compact: prefs.compactTaskbar,
              controller: _scroll,
              dark: prefs.useDarkShell,
              color: prefs.shellTint,
              leading: _leading(width),
              trailing: _tray(width),
              tasks: [for (final app in apps) _task(app, buttonWidth)],
            ),
          );
        },
      ),
    );
  }
}

/// 单个或分组窗口的任务栏预览。缩略图呈现同一客户区最后绘制的内容。
class const TaskPreviews({super.key, required final DeskApp app, required final Size area}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final session = DesktopSession.of(context), p = session.prefs;
    return ListenableBuilder(
      listenable: session.windows,
      builder: (context, _) {
        final group = session.taskGroup(app).toList();
        if (group.isEmpty) return const SizedBox.shrink();
        final edge = p.taskbarEdge;
        final vertical = edge.vertical;
        final card = Size(math.min(228, area.width - 12), math.min(172, area.height - 12));
        final width = math.min(area.width - 12, card.width * (vertical ? 1 : group.length));
        final height = math.min(area.height - 12, card.height * (vertical ? group.length : 1));
        final length = vertical ? height : width;
        final limit = (vertical ? area.height : area.width) - length;
        final start = (session.previewCenter - length / 2).clamp(0.0, limit);
        return Positioned(
          top: vertical
              ? start
              : edge == .top
              ? 0
              : null,
          bottom: edge == .bottom ? 0 : null,
          left: !vertical
              ? start
              : edge == .left
              ? 0
              : null,
          right: edge == .right ? 0 : null,
          width: width,
          height: height,
          child: Div(
            event: .new(onPointerEnter: (_) => session.retainPreview(), onPointerExit: (_) => session.leaveTask()),
            child: WinFlyoutSurface(
              dark: p.useDarkShell,
              translucent: p.transparency,
              color: p.shellTint,
              child: WinScrollStrip(
                axis: edge.axis,
                label: '预览',
                foreground: p.shellInk,
                child: Flex(
                  direction: edge.axis,
                  mainAxisSize: .min,
                  children: [
                    for (final task in group)
                      SizedBox.fromSize(
                        size: card,
                        child: Div(
                          key: ValueKey('peek-${task.pid}'),
                          event: .new(
                            onPointerEnter: (_) => session.beginPeek(window: task.window),
                            onPointerExit: (_) => session.endPeek(),
                          ),
                          child: WinWindowPreview(
                            key: ObjectKey(task),
                            window: task.window,
                            onPressed: () {
                              session.dismiss();
                              task.window.activate();
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
