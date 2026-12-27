import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../tasks/catalog.dart';
import '../tasks/model.dart';
import 'capture.dart';
import 'clock.dart';
import 'session.dart';

/// 游戏栏不创建新应用窗口。捕获命令仍指向进入游戏栏之前的活动窗口。
class const GameBar({super.key, required final DesktopCapture capture}) extends StatefulWidget {
  @override
  State<GameBar> createState() => _GameBarState();
}

class _GameBarState extends State<GameBar> {
  late DesktopSession s;
  final _visible = <WinSymbol>{.camera, .volume, .graph};
  DesktopCapture get capture => widget.capture;
  static const _text = Color(0xfff7f7f7);
  static const _dim = Color(0xffbfbfbf);

  Widget _black(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xf21c1c1c),
      border: Border.all(color: const Color(0x44ffffff)),
      boxShadow: const [BoxShadow(color: Color(0x52000000), blurRadius: 18, offset: Offset(0, 6))],
    ),
    child: child,
  );

  Widget _toggle(WinSymbol glyph, String title) => WinCommandButton(
    key: ValueKey('bar-${glyph.name}'),
    width: 43,
    height: 46,
    tooltip: title,
    selected: _visible.contains(glyph),
    onPressed: () => setState(() {
      if (!_visible.remove(glyph)) _visible.add(glyph);
    }),
    child: WinIcon(glyph, size: 20, color: _text),
  );

  Widget _toolbar(double width) => _black(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (width > 360)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: WinIcon(.gaming, size: 24)),
          if (width > 600)
            const Flexible(
              child: Padding(
                padding: EdgeInsets.only(right: 22),
                child: Text(
                  'Xbox Game Bar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          _toggle(.camera, '捕获'),
          const SizedBox(width: 3),
          _toggle(.volume, '音频'),
          const SizedBox(width: 3),
          _toggle(.graph, '性能'),
          if (width > 470)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: ShellClock(builder: (now) => Text(ShellClock.time(now), style: const TextStyle(fontSize: 16))),
            ),
          WinCommandButton(
            width: 42,
            height: 46,
            tooltip: '游戏栏设置',
            onPressed: () => s.launch(.settings, page: 'gamebar'),
            child: const WinIcon(.settings, size: 18),
          ),
          WinCommandButton(
            width: 42,
            height: 46,
            tooltip: '关闭游戏栏 (Esc)',
            onPressed: s.dismiss,
            child: const WinIcon(.close, size: 16),
          ),
        ],
      ),
    ),
  );

  Widget _card(WinSymbol id, String title, Widget body) => _black(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 15, end: 4),
          child: Row(
            children: [
              WinIcon(id, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              WinCommandButton(
                width: 34,
                height: 36,
                tooltip: '隐藏$title',
                onPressed: () => setState(() => _visible.remove(id)),
                child: const WinIcon(.close, size: 12),
              ),
            ],
          ),
        ),
        const ColoredBox(color: Color(0x29ffffff), child: SizedBox(height: 1)),
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: body),
      ],
    ),
  );

  Widget _capturePanel() => ListenableBuilder(
    listenable: Listenable.merge([capture, s.device, s.windows, s.files]),
    builder: (context, _) {
      final current = s.windows.active;
      final window = s.device.captureWindow;
      final location = s.device.captureLocation(s.files);
      final picture = capture.latest;
      final canCapture = !window || current != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              WinCommandButton(
                key: const ValueKey('capture-now'),
                width: 46,
                height: 46,
                style: const Style(bgColor: Color(0xff3e3e3e)),
                tooltip: '获取屏幕截图 (Ctrl+Shift+F12)',
                onPressed: capture.busy || !canCapture ? null : () => capture.save(s),
                child: const WinIcon(.camera, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(capture.busy ? '正在保存…' : '获取屏幕截图', style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      window ? current?.title ?? '请先打开一个窗口' : '整个示例桌面',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          WinCheckbox(
            key: const ValueKey('capture-active'),
            value: window,
            label: '只捕获活动窗口',
            onChanged: (v) => s.device.change(() => s.device.captureWindow = v),
          ),
          const SizedBox(height: 14),
          if (capture.error case final reason?)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(reason, style: const TextStyle(color: Color(0xffffb7b7))),
            ),
          if (picture != null && s.files.available(picture)) ...[
            WinHyperlink(
              '查看最新截图',
              key: const ValueKey('capture-latest'),
              onPressed: () => s.openEntry(picture),
              leading: const WinIcon(.picture),
            ),
            const SizedBox(height: 8),
          ],
          WinHyperlink(
            '打开捕获文件夹',
            key: const ValueKey('capture-gallery'),
            onPressed: () => s.files.available(location)
                ? s.launch(.explorer, file: location, newWindow: true)
                : s.launch(.settings, page: 'captures'),
            leading: const WinIcon(.folder),
          ),
        ],
      );
    },
  );

  Widget _audio() {
    final p = s.prefs;
    final quiet = p.muted || p.volume == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(s.device.activeOutput, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 9),
        Row(
          children: [
            WinCommandButton(
              width: 32,
              height: 32,
              tooltip: quiet ? '取消静音' : '静音',
              key: const ValueKey('game-mute'),
              onPressed: () => p.update((p) {
                p.muted = !quiet;
                if (quiet && p.volume == 0) p.volume = 30;
              }),
              child: WinIcon(quiet ? .mute : .volume, size: 18),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: WinSlider(
                key: const ValueKey('game-volume'),
                value: p.volume,
                step: 1,
                onChanged: (v) => p.update((p) {
                  p.volume = v;
                  p.muted = v == 0;
                }),
              ),
            ),
            SizedBox(width: 46, child: Text('${p.volume.round()}', textAlign: TextAlign.end)),
          ],
        ),
        const SizedBox(height: 14),
        WinHyperlink('应用音量和设备首选项', onPressed: () => s.launch(.settings, page: 'mixer')),
      ],
    );
  }

  Widget _content(BuildContext context, BoxConstraints box) {
    final side = math.min(38.0, box.maxWidth * .035);
    final width = box.maxWidth - side * 2;
    final columns = width >= 660;
    final size = columns ? math.min(340.0, (width - 24) / 2) : math.min(380.0, width);
    return SingleChildScrollView(
      hitTestBehavior: HitTestBehavior.deferToChild,
      padding: EdgeInsets.fromLTRB(side, 16, side, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toolbar(width),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: columns ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
            children: [
              SizedBox(
                width: size,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_visible.contains(WinSymbol.camera)) ...[
                      _card(.camera, '捕获', _capturePanel()),
                      const SizedBox(height: 18),
                    ],
                    if (_visible.contains(WinSymbol.volume)) ...[
                      _card(.volume, '音频', _audio()),
                      const SizedBox(height: 18),
                    ],
                    if (!columns && _visible.contains(WinSymbol.graph)) _card(.graph, '性能', const _Performance()),
                  ],
                ),
              ),
              if (columns && _visible.contains(WinSymbol.graph))
                SizedBox(width: size, child: _card(.graph, '性能', const _Performance())),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    s = DesktopSession.of(context);
    return ThemeModeProvider(
      data: const ThemeModeData(brightness: .dark),
      child: WinFluent(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.35,
          child: FocusScope(
            autofocus: true,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: _text, fontSize: 14, height: 1.34),
              child: IconTheme.merge(
                data: const IconThemeData(color: _text),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: s.dismiss,
                      child: const ColoredBox(color: Color(0x66000000)),
                    ),
                    LayoutBuilder(builder: _content),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 与任务管理器共用采样模型。收起性能组件、锁屏或关闭游戏栏时不留定时采样。
class _Performance extends StatefulWidget {
  const _Performance();
  @override
  State<_Performance> createState() => _PerformanceState();
}

class _PerformanceState extends State<_Performance> {
  late TaskMonitor _monitor;
  DesktopSession? _session;
  Resource _current = Resource.cpu;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = DesktopSession.of(context);
    if (s != _session) {
      if (_session != null) _monitor.dispose();
      _session = s;
      _monitor = TaskMonitor(s);
    }
    if (TickerMode.valuesOf(context).enabled) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _monitor.sample(.normal));
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _monitor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _monitor,
    builder: (context, _) {
      final max = _current == .memory ? TaskMonitor.usable : 100.0;
      final color = _current.ink(true);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final item in [Resource.cpu, Resource.gpu, Resource.memory])
                Expanded(
                  child: WinCommandButton(
                    key: ValueKey('game-${item.name}'),
                    selected: _current == item,
                    height: 62,
                    onPressed: () => setState(() => _current = item),
                    style: const Style(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 3)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item == .memory ? 'RAM' : item.label,
                            style: const TextStyle(color: Color(0xffd6d6d6), fontSize: 12),
                          ),
                          Text(
                            '${(_monitor.latest.read(item) / (item == .memory ? TaskMonitor.usable : 100) * 100).round()}%',
                            style: TextStyle(color: item.ink(true), fontWeight: FontWeight.w600, fontSize: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 100,
            child: WinHistoryChart(
              samples: _monitor.series(_current),
              color: color,
              maximum: max,
              phase: _monitor.tick,
              semanticLabel: _current.label,
            ),
          ),
          const SizedBox(height: 8),
          const Text('最近 60 秒  ·  模拟数据', style: TextStyle(fontSize: 12, color: Color(0xffbfbfbf))),
          const SizedBox(height: 14),
          WinHyperlink('打开任务管理器', onPressed: () => _session!.launch(.tasks, page: 'performance')),
        ],
      );
    },
  );
}
