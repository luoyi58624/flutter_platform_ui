import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'capture.dart';
import 'clipboard.dart';
import 'dock.dart';
import 'game_bar.dart';
import 'grid.dart';
import 'preferences.dart';
import 'search.dart';
import 'session.dart';
import 'start.dart';
import 'task_view.dart';
import 'taskbar.dart';
import 'tray.dart';
import 'wallpaper.dart';
import 'window_picker.dart';

/// 只有任务栏占用工作区，开始、搜索、任务视图和托盘共用一层互斥的浮出面板。
class DesktopWorkspace extends StatefulWidget {
  const DesktopWorkspace({super.key});
  @override
  State<DesktopWorkspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<DesktopWorkspace> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  bool _metaAlone = false;
  bool _peeking = false;
  final _panel = GlobalKey(), _bar = GlobalKey();
  final _capture = DesktopCapture();
  final _choices = GlobalKey<DesktopWindowPickerState>();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_systemKeys);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_systemKeys);
    _capture.dispose();
    super.dispose();
  }

  // Win+Tab 等桌面手势不能落进记事本变成制表符。只处理自己的焦点子树，
  // 不覆盖其他 Navigator（尤其是模拟应用中的模态对话框）的键盘输入。
  KeyEventResult _systemKeys(KeyEvent event) {
    if (_peeking &&
        event is KeyUpEvent &&
        (event.logicalKey == .comma || event.logicalKey == .metaLeft || event.logicalKey == .metaRight)) {
      _peeking = false;
      session.endPeek();
      return .handled;
    }
    if (event is KeyDownEvent && session.peek.value != null) {
      _peeking = false;
      session.endPeek();
      if (event.logicalKey == .escape) return .handled;
    }
    if (event is KeyDownEvent && event.logicalKey == .escape && session.draggingApp.value != null) {
      session.finishAppDrag();
      return .handled;
    }
    // 最后一扇窗口最小化时，焦点可能暂时在桌面路由自身。不能让这时的快捷键失效。
    final root = session.shellFocus;
    if (session.screen.value != .desktop || !root.hasFocus && root.enclosingScope?.hasPrimaryFocus != true) {
      _metaAlone = false;
      return .ignored;
    }
    if (_choices.currentState?.handleKey(event) == true) {
      _metaAlone = false;
      return .handled;
    }
    final key = event.logicalKey, keyboard = HardwareKeyboard.instance;
    final meta = key == LogicalKeyboardKey.metaLeft || key == LogicalKeyboardKey.metaRight;
    if (meta) {
      if (event is KeyDownEvent) _metaAlone = true;
      if (event is KeyUpEvent && _metaAlone) {
        _metaAlone = false;
        session.toggle(.start);
        return .handled;
      }
      return .ignored;
    }
    if (event is! KeyDownEvent) return .ignored;
    _metaAlone = false;
    if (keyboard.isMetaPressed && keyboard.isControlPressed) {
      if (key != .keyD && key != .f4 && key != .arrowLeft && key != .arrowRight) return .ignored;
      final manager = session.windows;
      final desks = manager.workspaces;
      final current = manager.currentWorkspace;
      final index = desks.indexOf(current);
      session.dismiss();
      switch (key) {
        case .keyD:
          manager.createWorkspace();
        case .f4:
          current.close();
        case .arrowLeft:
          if (index > 0) desks[index - 1].activate();
        case .arrowRight:
          if (index < desks.length - 1) desks[index + 1].activate();
        default:
          return .ignored;
      }
    } else if (const Shortcut(.keyV, control: true, alt: true).matches(event)) {
      session.toggle(.clipboard);
    } else if (prefs.gameBar && const Shortcut(.keyG, control: true, shift: true).matches(event)) {
      session.toggle(.game);
    } else if (prefs.gameBar && const Shortcut(.f12, control: true, shift: true).matches(event)) {
      unawaited(_capture.save(session));
    } else if (const Shortcut(.escape, control: true, shift: true).matches(event)) {
      session.launch(.tasks);
    } else if (const Shortcut(.escape, control: true).matches(event)) {
      session.toggle(.start);
    } else if (keyboard.isMetaPressed) {
      const digits = <LogicalKeyboardKey>[
        .digit1,
        .digit2,
        .digit3,
        .digit4,
        .digit5,
        .digit6,
        .digit7,
        .digit8,
        .digit9,
        .digit0,
      ];
      final index = digits.indexOf(key);
      if (index >= 0) {
        final items = session.taskbarApps;
        if (index < items.length) session.pressTask(items[index], newWindow: keyboard.isShiftPressed);
        return .handled;
      }
      switch (key) {
        case LogicalKeyboardKey.keyD:
          session.dismiss();
          session.windows.toggleDesktop();
        case LogicalKeyboardKey.keyE:
          session.launch(.explorer, newWindow: true);
        case LogicalKeyboardKey.comma:
          _peeking = true;
          session.beginPeek(keyboard: true);
        case LogicalKeyboardKey.keyI:
          session.launch(.settings);
        case LogicalKeyboardKey.keyR:
          session.launch(.run);
        case LogicalKeyboardKey.keyS:
          session.toggle(.search);
        case LogicalKeyboardKey.keyA:
          session.toggle(.notifications);
        case LogicalKeyboardKey.keyV:
          session.toggle(.clipboard);
        case LogicalKeyboardKey.keyG:
          session.toggle(.game);
        case LogicalKeyboardKey.equal || LogicalKeyboardKey.add || LogicalKeyboardKey.numpadAdd:
          prefs.update((p) {
            if (p.magnifier) p.magnification = math.min(p.magnification + 25, 400);
            p.magnifier = true;
          });
        case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
          prefs.update((p) {
            p.magnification = math.max(p.magnification - 25, 100);
            if (p.magnification == 100) p.magnifier = false;
          });
        case LogicalKeyboardKey.escape:
          prefs.update((p) => p.magnifier = false);
        case LogicalKeyboardKey.tab:
          session.toggle(.taskView);
        case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
          final w = session.windows.active;
          if (w != null && w.resizable && prefs.snapping && session.workArea.width >= w.minimumSize.width * 2) {
            session.dismiss();
            w.arrange(key == .arrowLeft ? .left : .right);
            _choices.currentState?.assist(w);
          }
        case LogicalKeyboardKey.arrowUp:
          session.windows.active?.maximize();
        case LogicalKeyboardKey.arrowDown:
          final w = session.windows.active;
          if (w != null) {
            w.mode == .normal ? w.minimize() : w.restore();
          }
        default:
          return .ignored;
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  KeyEventResult _keys(FocusNode _, KeyEvent event) {
    // 先由搜索框、日历和子菜单处理 Esc，未消费时才收起整个面板。
    if (event is KeyDownEvent &&
        event.logicalKey == .escape &&
        (session.panel.value != .none || session.preview.value != null)) {
      session.dismiss();
      return .handled;
    }
    return .ignored;
  }

  bool _contains(GlobalKey key, Offset position) {
    final render = key.currentContext?.findRenderObject();
    return render is RenderBox && render.hasSize && render.size.contains(render.globalToLocal(position));
  }

  Widget _flyout(ShellPanel panel, Size area) {
    if (panel == .none) return const SizedBox.shrink();
    final (width, height) = switch (panel) {
      .search => (712.0, 556.0),
      .clipboard => (355.0, 425.0),
      .clock => (360.0, 590.0),
      .volume => (360.0, 108.0),
      .notifications => (360.0, area.height),
      .network => (360.0, 490.0),
      .language => (286.0, 170.0),
      .battery => (344.0, 200.0),
      .tray => (184.0, 110.0),
      _ => (area.width, area.height),
    };
    final start = panel == .start || panel == .search;
    final edge = prefs.taskbarEdge;
    final rightInset = !edge.vertical && panel == .tray && area.width > 500 ? 125.0 : 0.0;
    final top = edge == .top || edge.vertical && start;
    final left = edge == .left || !edge.vertical && start;
    final origin = switch (edge) {
      .left => const Offset(-28, 0),
      .right => const Offset(28, 0),
      .top => const Offset(0, -28),
      .bottom => const Offset(0, 28),
    };
    final target = Size(math.min(width, area.width - rightInset), math.min(height, area.height));
    final duration = !prefs.animations ? Duration.zero : const Duration(milliseconds: 145);
    return Positioned(
      left: left ? 0 : null,
      right: left ? null : rightInset,
      bottom: top ? null : 0,
      top: top ? 0 : null,
      width: panel == .start ? null : target.width,
      height: panel == .volume || panel == .start ? null : target.height,
      child: KeyedSubtree(
        key: _panel,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(panel),
          duration: duration,
          tween: Tween(begin: 0, end: 1),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => Div(
            style: .new(transform: .translate(origin.dx * (1 - t), origin.dy * (1 - t))),
            child: Div(
              style: .new(opacity: t),
              child: child,
            ),
          ),
          child: FocusScope(
            autofocus: true,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.35,
              child: switch (panel) {
                .start => StartMenu(area: area),
                .search => const DesktopSearch(),
                .clipboard => const DesktopClipboard(),
                .taskView => const DesktopTaskView(),
                .volume => Div(
                  style: .new(maxHeight: area.height, minHeight: target.height),
                  child: const TrayPanel(type: .volume),
                ),
                _ => TrayPanel(type: panel),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _desk() => Stack(
    clipBehavior: Clip.hardEdge,
    children: [
      Positioned.fill(
        child: ValueListenableBuilder(
          valueListenable: session.peek,
          child: const DesktopGrid(),
          builder: (context, peek, desktop) => WinWindowHost(
            peek: peek,
            manager: session.windows,
            snap: prefs.snapping,
            onSnap: (w) => _choices.currentState?.assist(w),
            background: desktop,
          ),
        ),
      ),
      Positioned.fill(child: DesktopWindowPicker(key: _choices)),
    ],
  );

  Widget _panels(ShellPanel panel, Size area) => Stack(
    clipBehavior: Clip.hardEdge,
    children: [
      if (panel != .none && panel != .game) _flyout(panel, area),
      ValueListenableBuilder(
        valueListenable: session.preview,
        builder: (context, app, _) => app == null ? const SizedBox.shrink() : TaskPreviews(app: app, area: area),
      ),
      ValueListenableBuilder(
        valueListenable: session.toast,
        builder: (context, alert, _) => alert == null
            ? const SizedBox.shrink()
            : Positioned(
                left: prefs.taskbarEdge == .left ? 12 : null,
                right: prefs.taskbarEdge == .left ? null : 12,
                top: prefs.taskbarEdge == .top ? 12 : null,
                bottom: prefs.taskbarEdge == .top ? null : 12,
                width: math.min(360, math.max(1, area.width - 24)),
                child: _Notification(key: ObjectKey(alert), alert: alert),
              ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    return Focus(
      focusNode: session.shellFocus,
      onKeyEvent: _keys,
      child: LayoutBuilder(
        builder: (context, box) {
          // 窗口极小时缩放整个工作台，不让原生固定命令区互相遮挡。
          if (box.maxWidth < 320 || box.maxHeight < 275) {
            final factor = math.min(box.maxWidth / 320, box.maxHeight / 275);
            if (factor <= 0) return const SizedBox.shrink();
            return FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(width: box.maxWidth / factor, height: box.maxHeight / factor, child: _body()),
            );
          }
          return _body();
        },
      ),
    );
  }

  Widget _body() => Stack(
    fit: StackFit.expand,
    children: [
      Div(
        event: .new(
          behavior: .deferToChild,
          onPointerHover: (event) => _capture.pointer = event.localPosition,
          onPointerDown: (event) => _capture.pointer = event.localPosition,
        ),
        child: RepaintBoundary(key: _capture.boundary, child: _workspace()),
      ),
      ValueListenableBuilder(
        valueListenable: session.panel,
        builder: (context, panel, _) => panel == .game ? GameBar(capture: _capture) : const SizedBox.shrink(),
      ),
    ],
  );

  Widget _workspace() => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(child: DesktopWallpaper(preferences: prefs)),
      ValueListenableBuilder(
        valueListenable: session.panel,
        builder: (context, panel, _) => LayoutBuilder(
          builder: (context, box) {
            final dock = DockLayout(box.biggest, prefs);
            session.workBounds = dock.work;
            return Div(
              event: .new(
                behavior: .deferToChild,
                onPointerDown: (event) {
                  if (panel != .none &&
                      !_contains(_panel, event.globalPosition) &&
                      !_contains(_bar, event.globalPosition)) {
                    session.dismiss();
                  }
                },
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fromRect(rect: dock.work, child: _desk()),
                  Positioned.fromRect(rect: dock.panels, child: _panels(panel, dock.panels.size)),
                  TaskbarDock(layout: dock, barKey: _bar),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class const _Notification({super.key, required final SessionAlert alert}) extends StatefulWidget {
  @override
  State<_Notification> createState() => _NotificationState();
}

class _NotificationState extends State<_Notification> {
  Timer? _timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = DesktopSession.of(context);
    _timer ??= Timer(Duration(seconds: s.prefs.bannerSeconds), () {
      if (mounted && s.toast.value == widget.alert) s.toast.value = null;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = DesktopSession.of(context);
    final notice = widget.alert;
    return WinFlyoutSurface(
      translucent: false,
      dark: s.prefs.useDarkShell,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (notice.source != null) ...[notice.source!.icon(18), const SizedBox(width: 8)],
                Expanded(
                  child: Text(
                    notice.title,
                    style: .new(fontWeight: .w600, maxLines: 1, textOverflow: .ellipsis),
                  ),
                ),
                WinCommandButton(
                  tooltip: '关闭通知',
                  width: 32,
                  height: 30,
                  onPressed: () => s.toast.value = null,
                  child: const WinIcon(.close, size: 14),
                ),
              ],
            ),
            Text(notice.text, style: .new(maxLines: 4, textOverflow: .ellipsis)),
          ],
        ),
      ),
    );
  }
}
