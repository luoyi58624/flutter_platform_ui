import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:core_widgets/base_widgets.dart' show Button, Slider, Switch;
import 'package:core_widgets/cores.dart' show Div, Scroll, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;

import 'example_page.dart';

/// 用相同的反弹轨迹对照逐 Div 样式动画与 Canvas 绘制。
class DivParticlesPage extends StatefulWidget {
  const DivParticlesPage({super.key});

  @override
  State<DivParticlesPage> createState() => _DivParticlesPageState();
}

typedef _FrameSample = ({double rate, double uiMs, double rasterMs});

class _DivParticlesPageState extends State<DivParticlesPage> {
  static const _min = 100;
  static const _max = 1000;
  static const _ink = Color(0xff13283a);
  static const _muted = Color(0xff506879);
  static const _accent = Color(0xff087d72);
  static const _line = Color(0xffd6e5e9);

  final _sample = ValueNotifier<_FrameSample?>(null);
  int _count = _min;
  bool _running = false;
  bool _useCanvas = false;
  bool _skipFrameBatch = false;
  bool? _reduceMotion;
  int? _sampleStart;
  int _frames = 0;
  int _buildUs = 0;
  int _rasterUs = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_record);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion == null) _running = !reduce;
    if (_reduceMotion == false && reduce) {
      _running = false;
      _resetWindow();
    }
    _reduceMotion = reduce;
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_record);
    _sample.dispose();
    super.dispose();
  }

  /// 读引擎的整帧数据，不另开逐帧 Ticker，也不因采样而重建粒子区。
  void _record(List<FrameTiming> timings) {
    if (!_running) return;
    if (_skipFrameBatch) {
      // 引擎批量回报帧时序；切换后的首批可能还带着旧渲染器的帧。
      _skipFrameBatch = false;
      return;
    }
    for (final timing in timings) {
      final now = timing.timestampInMicroseconds(.vsyncStart);
      if (_sampleStart == null) {
        _sampleStart = now;
        continue;
      }
      final elapsed = now - _sampleStart!;
      _frames++;
      _buildUs += timing.buildDuration.inMicroseconds;
      _rasterUs += timing.rasterDuration.inMicroseconds;
      if (elapsed < Duration.microsecondsPerSecond) continue;
      _sample.value = (
        rate: _frames * Duration.microsecondsPerSecond / elapsed,
        uiMs: _buildUs / _frames / 1000,
        rasterMs: _rasterUs / _frames / 1000,
      );
      _resetWindow(now);
    }
  }

  void _resetWindow([int? start]) {
    _sampleStart = start;
    _frames = _buildUs = _rasterUs = 0;
  }

  void _toggle() {
    _resetWindow();
    setState(() => _running = !_running);
    if (_running) _sample.value = null;
  }

  void _setCount(double value) {
    final next = value.round();
    if (next == _count) return;
    _resetWindow();
    _sample.value = null;
    setState(() => _count = next);
  }

  void _setCanvas(bool value) {
    if (_useCanvas == value) return;
    _resetWindow();
    _skipFrameBatch = true;
    _sample.value = null;
    setState(() => _useCanvas = value);
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: 'Div 粒子压测',
    trailing: _rendererSwitch(),
    child: Div(
      style: const .new(bgColor: .new(0xfff0f5f7)),
      child: LayoutBuilder(
        builder: (_, bounds) => Scroll(
          padding: const .all(14),
          children: [
            Center(
              child: SizedBox(
                width: 1040,
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 12,
                  children: [
                    _controls(),
                    SizedBox(
                      height: (bounds.maxHeight - 206).clamp(170.0, 560.0),
                      child: _ParticleArena(count: _count, running: _running, useCanvas: _useCanvas),
                    ),
                    _label(
                      '${_useCanvas ? 'Canvas 集中绘制' : '逐 Div 样式动画'} · 圆点只和边界反弹。读数是整帧平均值；建议用 Profile 模式比较。',
                      size: 12,
                      color: _muted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _rendererSwitch() => Switch(
    key: const .new('div-particle-renderer'),
    value: _useCanvas,
    onChanged: _setCanvas,
    style: const .new(
      minHeight: 40,
      alignment: .center,
      padding: .symmetric(horizontal: 5),
      borderRadius: .all(.circular(8)),
      cursor: SystemMouseCursors.click,
      onFocusVisible: .new(outline: .new(outlineColor: _accent, outlineWidth: 2)),
    ),
    labelBuilder: (indicator) => Row(
      mainAxisSize: .min,
      spacing: 6,
      children: [
        _label('Canvas', size: 12, weight: .w700),
        indicator,
      ],
    ),
    builder: (context, _) {
      final enabled = Div.of(context).isSelected;
      return Div(
        style: .new(
          width: 38,
          height: 22,
          padding: const .all(3),
          alignment: enabled ? .centerRight : .centerLeft,
          borderRadius: .circular(11),
          bgColor: enabled ? _accent : const .new(0xff9eafb9),
        ),
        child: const Div(
          style: .new(width: 16, height: 16, bgColor: .new(0xffffffff), borderRadius: .all(.circular(8))),
        ),
      );
    },
  );

  Widget _controls() => Div(
    style: .new(
      bgColor: const .new(0xffffffff),
      padding: const .all(12),
      border: const .all(borderColor: _line),
      borderRadius: .circular(16),
    ),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: _label('$_count 个 ${_useCanvas ? '粒子' : 'Div'}', size: 24, weight: .w800)),
            Button(
              key: const .new('div-particle-playback'),
              onTap: (_) => _toggle(),
              style: .new(
                minHeight: 44,
                padding: const .symmetric(horizontal: 12),
                bgColor: _running ? const .new(0xffe4f1ef) : _accent,
                color: _running ? _ink : const .new(0xffffffff),
                borderRadius: .circular(10),
                fontSize: 13,
                fontWeight: .w700,
                cursor: SystemMouseCursors.click,
                onHover: const .new(opacity: .8),
                onFocusVisible: const .new(outline: .new(outlineColor: _accent, outlineWidth: 2)),
              ),
              child: _running ? '暂停运动' : '继续运动',
            ),
          ],
        ),
        Slider<double>(
          key: const .new('div-particle-count'),
          value: _count.toDouble(),
          min: _min.toDouble(),
          max: _max.toDouble(),
          step: 1,
          valueLabelDisplay: .off,
          valueLabelFormat: (value, _) => '${value.round()} 个粒子',
          builder: (_, state) => .new(
            trackHeight: 6,
            style: const .new(cursor: SystemMouseCursors.click),
            rail: _track(_line),
            fill: _track(_accent),
            thumbBuilder: (_, index) => Div(
              style: .new(
                bgColor: const .new(0xffffffff),
                border: const .all(borderColor: _accent, borderWidth: 4),
                borderRadius: .circular(10),
                outline: state.isThumbFocused(index) ? const .new(outlineColor: _accent, outlineWidth: 2) : null,
              ),
            ),
          ),
          onChanged: _setCount,
        ),
        Row(
          mainAxisAlignment: .spaceBetween,
          children: [
            _label('$_min', size: 11, color: _muted),
            _label('$_max', size: 11, color: _muted),
          ],
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder(
          valueListenable: _sample,
          builder: (_, sample, _) => Row(
            spacing: 8,
            children: [
              Expanded(child: _readout('估算 FPS', sample == null ? '—' : sample.rate.toStringAsFixed(1))),
              Expanded(child: _readout('UI', sample == null ? '— ms' : '${sample.uiMs.toStringAsFixed(2)} ms')),
              Expanded(child: _readout('光栅', sample == null ? '— ms' : '${sample.rasterMs.toStringAsFixed(2)} ms')),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _readout(String label, String value) => Div(
    style: .new(bgColor: const .new(0xffeff6f7), borderRadius: .circular(9), padding: const .all(7)),
    child: Column(
      crossAxisAlignment: .start,
      children: [
        _label(label, size: 10, color: _muted),
        _label(value, size: 14, weight: .w700),
      ],
    ),
  );

  Widget _track(Color color) => Div(
    style: .new(bgColor: color, borderRadius: .circular(4)),
  );

  Widget _label(String text, {required double size, Color color = _ink, FontWeight? weight}) => Div(
    style: .new(fontSize: size, color: color, fontWeight: weight),
    child: text,
  );
}

class _ParticleArena extends StatefulWidget {
  const _ParticleArena({required this.count, required this.running, required this.useCanvas});

  final int count;
  final bool running;
  final bool useCanvas;

  @override
  State<_ParticleArena> createState() => _ParticleArenaState();
}

typedef _ParticleViews = ({Div running, Div paused});

class _ParticleArenaState extends State<_ParticleArena> {
  final _random = math.Random(1703);
  final _seeds = <_ParticleSeed>[];
  final _views = <_ParticleViews>[];
  Size? _lastSize;

  @override
  void didUpdateWidget(_ParticleArena oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.useCanvas && !oldWidget.useCanvas) _views.clear();
  }

  @override
  Widget build(BuildContext context) => Div(
    style: .new(bgColor: const .new(0xff142a3c), borderRadius: .circular(16), padding: const .all(7)),
    child: Div(
      style: const .new(bgColor: .new(0xff091622), clipBehavior: .hardEdge),
      child: LayoutBuilder(
        builder: (_, bounds) {
          final size = bounds.biggest;
          if (_lastSize != size) {
            _lastSize = size;
            _views.clear();
          }
          while (_seeds.length < widget.count) {
            _seeds.add(_ParticleSeed(_random));
          }
          return IgnorePointer(
            child: RepaintBoundary(
              child: SizedBox.expand(
                key: const .new('div-particle-field'),
                child: widget.useCanvas
                    ? _CanvasParticles(seeds: _seeds, count: widget.count, running: widget.running)
                    : _divParticles(size),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _divParticles(Size size) {
    // 保留原有节点与动画声明；滑动数量时只增删末尾粒子。
    while (_views.length < widget.count) {
      final index = _views.length;
      _views.add(_seeds[index].inBounds(size, .new('div-particle-$index')));
    }
    return Stack(
      alignment: .topLeft,
      clipBehavior: .none,
      children: [for (var i = 0; i < widget.count; i++) widget.running ? _views[i].running : _views[i].paused],
    );
  }
}

/// 两个轴各自反射。只在撞边时放关键帧，段内走直线，100% 回到 0% 的位置和方向。
class _ParticleSeed {
  _ParticleSeed(math.Random random)
    : diameter = 4 + 6 * random.nextDouble(),
      color = _colors[random.nextInt(_colors.length)],
      duration = .new(milliseconds: 7500 + random.nextInt(10000)),
      xHalf = random.nextBool() ? 25 : 50,
      yHalf = random.nextBool() ? 25 : 50,
      xPhase = random.nextInt(100),
      yPhase = random.nextInt(100);

  static const List<Color> _colors = [
    .new(0xff67ead1),
    .new(0xff5baefa),
    .new(0xff8295fa),
    .new(0xfff3b65f),
    .new(0xffe88ab4),
  ];

  final double diameter;
  final Color color;
  final Duration duration;
  final int xHalf, yHalf, xPhase, yPhase;

  _ParticleViews inBounds(Size size, Key key) {
    final frames = <int, Style>{};
    for (var t = 0; t <= 100; t++) {
      if (t != 0 && t != 100 && (t + xPhase) % xHalf != 0 && (t + yPhase) % yHalf != 0) continue;
      final position = positionAt(size, t);
      frames[t] = .new(transform: .translate(position.dx, position.dy));
    }
    Div node({required bool paused}) => Div(
      key: key,
      style: .new(
        width: diameter,
        height: diameter,
        bgColor: color,
        borderRadius: .circular(diameter / 2),
        transform: frames[0]!.transform,
        animation: [
          .new(
            keyframes: frames,
            animationDuration: duration,
            animationTimingFunction: Curves.linear,
            animationIterationCount: double.infinity,
            animationPlayState: paused,
          ),
        ],
      ),
    );
    return (running: node(paused: false), paused: node(paused: true));
  }

  /// 两种渲染器用同一套位置函数；Canvas 以圆心绘制，Div 以左上角定位。
  Offset positionAt(Size size, num percent, {double centerOffset = 0}) => .new(
    centerOffset + math.max(0.0, size.width - diameter) * _fold(percent + xPhase, xHalf),
    centerOffset + math.max(0.0, size.height - diameter) * _fold(percent + yPhase, yHalf),
  );

  double _fold(num t, int half) => 1 - ((t % (2 * half)) - half).abs() / half;
}

/// Canvas 模式仅有一个时钟和一个绘制节点，粒子本身不参与 Widget 树或布局。
class _CanvasParticles extends StatefulWidget {
  const _CanvasParticles({required this.seeds, required this.count, required this.running});

  final List<_ParticleSeed> seeds;
  final int count;
  final bool running;

  @override
  State<_CanvasParticles> createState() => _CanvasParticlesState();
}

class _CanvasParticlesState extends State<_CanvasParticles> with SingleTickerProviderStateMixin {
  final _elapsedUs = ValueNotifier(0);
  final _birthUs = <int>[];
  late final Ticker _ticker;
  int _resumeBaseUs = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => _elapsedUs.value = _resumeBaseUs + elapsed.inMicroseconds);
    _syncCount();
    if (widget.running) _ticker.start();
  }

  @override
  void didUpdateWidget(_CanvasParticles oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCount();
    if (widget.running == oldWidget.running) return;
    if (widget.running) {
      _resumeBaseUs = _elapsedUs.value;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  /// 增量新增和 Div 一样从种子初始位置起跑，剩余粒子的时钟不受滑块影响。
  void _syncCount() {
    if (_birthUs.length > widget.count) _birthUs.length = widget.count;
    while (_birthUs.length < widget.count) {
      _birthUs.add(_elapsedUs.value);
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const .new('div-particle-canvas'),
    willChange: widget.running,
    painter: _CanvasParticlePainter(seeds: widget.seeds, count: widget.count, elapsedUs: _elapsedUs, birthUs: _birthUs),
  );

  @override
  void dispose() {
    _ticker.dispose();
    _elapsedUs.dispose();
    super.dispose();
  }
}

/// 时钟直接触发重绘，无需逐帧进入 build 或 layout。
class _CanvasParticlePainter extends CustomPainter {
  _CanvasParticlePainter({required this.seeds, required this.count, required this.elapsedUs, required this.birthUs})
    : super(repaint: elapsedUs);

  final List<_ParticleSeed> seeds;
  final int count;
  final ValueNotifier<int> elapsedUs;
  final List<int> birthUs;
  final _brush = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final now = elapsedUs.value;
    for (var i = 0; i < count; i++) {
      final seed = seeds[i];
      final period = seed.duration.inMicroseconds;
      final percent = ((now - birthUs[i]) % period) * 100 / period;
      final radius = seed.diameter / 2;
      canvas.drawCircle(seed.positionAt(size, percent, centerOffset: radius), radius, _brush..color = seed.color);
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasParticlePainter oldDelegate) => oldDelegate.count != count;
}
