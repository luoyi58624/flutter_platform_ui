import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:core_widgets/base_widgets.dart' show Button, Slider;
import 'package:core_widgets/cores.dart' show Div, Scroll, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import 'example_page.dart';

/// 让 100–1000 个实际挂载的 Div 同时运行独立的 Style 位移动画。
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

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: 'Div 粒子压测',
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
                      child: _ParticleArena(count: _count, running: _running),
                    ),
                    _label('圆点只和边界反弹。读数是整帧平均值；比较性能建议用 Profile 模式。', size: 12, color: _muted),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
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
            Expanded(child: _label('$_count 个 Div', size: 24, weight: .w800)),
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
  const _ParticleArena({required this.count, required this.running});

  final int count;
  final bool running;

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
          // 保留原有节点与动画声明；滑动数量时只增删末尾粒子。
          while (_views.length < widget.count) {
            final index = _views.length;
            if (index == _seeds.length) _seeds.add(_ParticleSeed(_random));
            _views.add(_seeds[index].inBounds(size, .new('div-particle-$index')));
          }
          return IgnorePointer(
            child: SizedBox.expand(
              key: const .new('div-particle-field'),
              child: Stack(
                alignment: .topLeft,
                clipBehavior: .none,
                children: [
                  for (var i = 0; i < widget.count; i++) widget.running ? _views[i].running : _views[i].paused,
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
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
    final maxX = math.max(0.0, size.width - diameter);
    final maxY = math.max(0.0, size.height - diameter);
    final frames = <int, Style>{
      for (var t = 0; t <= 100; t++)
        if (t == 0 || t == 100 || (t + xPhase) % xHalf == 0 || (t + yPhase) % yHalf == 0)
          t: .new(transform: .translate(maxX * _fold(t + xPhase, xHalf), maxY * _fold(t + yPhase, yHalf))),
    };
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

  double _fold(int t, int half) => 1 - ((t % (2 * half)) - half).abs() / half;
}
