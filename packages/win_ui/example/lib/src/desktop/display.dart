import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'clock.dart';
import 'dock.dart';
import 'focus_reader.dart';
import 'preferences.dart';
import 'session.dart';
import 'wallpaper.dart';

/// 在同一个变换里放置整个虚拟桌面，包括路由、浮层和对话框。
/// 切换显示模式只重新约束子树，不能丢掉焦点、草稿或打开的窗口。
class const DesktopDisplay({super.key, required final Widget child}) extends StatefulWidget {
  static Size logicalSize(Size host, DisplayMode mode, {double minimumWidth = 320}) {
    final target = mode.resolution ?? host;
    final rotated = mode.portrait && target.width > target.height ? Size(target.height, target.width) : target;
    final factor = math.min(mode.scale, math.min(rotated.width / minimumWidth, rotated.height / 275));
    return factor > 0 ? rotated / factor : Size.zero;
  }

  @override
  State<DesktopDisplay> createState() => _DisplayState();
}

class _DisplayState extends State<DesktopDisplay> {
  DesktopSession? _session;
  DesktopSession get session => _session!;
  Timer? _blank, _sleep;
  (int, int)? _policy;
  DateTime? _last;
  bool _automaticBlank = false;
  FocusNode? _returnTo;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_activityKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DesktopSession.of(context);
    if (next != _session) {
      _session?.screen.removeListener(_screenChanged);
      _session = next;
      next.screen.addListener(_screenChanged);
      _policy = null;
    }
    final p = next.prefs;
    final policy = (p.screenMinutes, p.sleepMinutes);
    if (_policy != policy) {
      _policy = policy;
      _reset();
    }
  }

  void _screenChanged() {
    if (session.screen.value != .desktop) {
      _returnTo ??= FocusManager.instance.primaryFocus;
    } else {
      final node = _returnTo;
      _returnTo = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && session.screen.value == .desktop && node?.context?.mounted == true && node!.canRequestFocus) {
          node.requestFocus();
        }
      });
    }
    // 自动熄屏后继续等待睡眠时限，不重新计时。
    if (session.screen.value == .blank && _automaticBlank) return;
    _automaticBlank = false;
    _reset();
  }

  void _reset() {
    _blank?.cancel();
    _sleep?.cancel();
    if (session.screen.value != .desktop) return;
    final (blank, sleep) = _policy!;
    if (blank > 0 && (sleep == 0 || blank < sleep)) {
      _blank = Timer(Duration(minutes: blank), () {
        session.dismiss();
        _automaticBlank = true;
        session.screen.value = .blank;
      });
    }
    if (sleep > 0) {
      _sleep = Timer(Duration(minutes: sleep), () {
        session.dismiss();
        session.screen.value = .asleep;
      });
    }
  }

  /// 只观察是否有活动，不存储键值。悬停连续变化时至多每秒更新一次休眠计时器。
  void _activity([PointerEvent? event]) {
    if (!mounted || _session == null) return;
    if (session.screen.value == .blank) {
      if (event is PointerHoverEvent) session.resume();
      return;
    }
    if (session.screen.value != .desktop) return;
    final now = session.now();
    if (_last != null && now.difference(_last!).inSeconds == 0) return;
    _last = now;
    _reset();
  }

  KeyEventResult _activityKey(KeyEvent event) {
    if (mounted && _session != null && session.screen.value != .desktop) {
      if (event is KeyDownEvent) session.resume();
      return .handled;
    }
    if (mounted && event is KeyDownEvent) _activity();
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_activityKey);
    _session?.screen.removeListener(_screenChanged);
    _blank?.cancel();
    _sleep?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Div(
    event: .new(
      behavior: .deferToChild,
      onPointerHover: (e) => _activity(e.pointerEvent),
      onPointerDown: (e) => _activity(e.pointerEvent),
      onPointerMove: (e) => _activity(e.pointerEvent),
      onPointerSignal: (e) => _activity(e.pointerEvent),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        session.nativeSize = size;
        final prefs = session.prefs;
        final edge = prefs.taskbarEdge;
        final logical = DesktopDisplay.logicalSize(
          size,
          prefs.display,
          minimumWidth: edge.vertical ? 320 + edge.thickness(compact: prefs.compactTaskbar) : 320,
        );
        // FittedBox 同时缩放窗口和菜单。单个逻辑像素对应的实际像素数也必须包含这层缩放。
        final media = MediaQuery.of(context);
        final scale = size.isEmpty || logical.isEmpty
            ? 1.0
            : math.min(size.width / logical.width, size.height / logical.height);
        return Div(
          style: .new(bgColor: const .new(0xff050505)),
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: logical.width,
              height: logical.height,
              child: MediaQuery(
                data: DockLayout(
                  logical,
                  prefs,
                ).overlayMedia(scale == 1 ? media : media.copyWith(devicePixelRatio: media.devicePixelRatio * scale)),
                child: ValueListenableBuilder(
                  valueListenable: session.screen,
                  child: widget.child,
                  builder: (context, screen, child) {
                    final covered = screen != SessionScreen.desktop;
                    final prefs = session.prefs;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ExcludeFocus(
                          excluding: covered,
                          child: Offstage(
                            offstage: covered,
                            child: TickerMode(
                              enabled: !covered,
                              child: WinMagnifier(
                                enabled: prefs.magnifier && !covered,
                                highlightPointer: prefs.largerCursor && !covered,
                                magnification: prefs.magnification / 100,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [child!, if (prefs.narrator && !covered) const FocusReader()],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (covered) _SessionCover(screen: screen),
                        if (prefs.brightness < 100 || prefs.nightLight || prefs.saver && prefs.dimOnSaver)
                          Div(
                            style: .new(pointerEvents: .none),
                            child: Div(
                              style: .new(
                                bgColor: .alphaBlend(
                                  const Color(0xffff9500)
                                      .withValues(alpha: prefs.nightLight ? prefs.nightStrength * .0027 : 0),
                                  const Color(0xff000000).withValues(
                                    alpha:
                                        (100 - prefs.brightness) * .006 + (prefs.saver && prefs.dimOnSaver ? .12 : 0.0),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// 屏幕遮罩位于整个导航器之上。锁定期间对话框不能漏出、抢键或接受点击。
class const _SessionCover({required final SessionScreen screen}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = DesktopSession.of(context);
    void resume() => s.resume();
    return FocusScope(
      autofocus: true,
      child: Div(
        event: .new(behavior: .opaque, onTap: (_) => resume()),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (screen == .locked) DesktopWallpaper(preferences: s.prefs, wallpaper: s.prefs.lockWallpaper),
            Div(style: .new(bgColor: .new(screen == .locked ? 0x66000000 : 0xff060606))),
            if (screen != .blank)
              Div(
                style: .new(color: const .new(0xffffffff), fontSize: 16, fontFamily: 'Segoe UI'),
                child: Div(
                  style: .new(alignment: const Alignment(-.85, .68), width: '100%', height: '100%'),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (screen == .locked)
                          ShellClock(
                            builder: (now) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ShellClock.time(now, hour24: s.prefs.hour24),
                                  style: .new(fontSize: 78, fontWeight: .w300),
                                ),
                                Text(ShellClock.longDate(now), style: .new(fontSize: 24)),
                                if (s.prefs.lockAgenda)
                                  for (final entry in s.calendar.on(now).take(2))
                                    SizedBox(
                                      width: 360,
                                      child: Text(entry.summary, style: .new(maxLines: 1, textOverflow: .ellipsis)),
                                    ),
                              ],
                            ),
                          )
                        else
                          Text(screen == .off ? '已关闭示例桌面' : '桌面正在睡眠', style: .new(fontSize: 24)),
                        const SizedBox(height: 18),
                        const Text('单击或按任意键继续'),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
