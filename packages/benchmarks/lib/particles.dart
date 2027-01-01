import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' show FrameTiming;

import 'package:core_widgets/base_widgets.dart' show Button, Slider, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/painting.dart' show LinearGradient;
import 'package:flutter/rendering.dart'
    show ContainerBoxParentData, ContainerRenderObjectMixin, PaintingContext, PipelineOwner, RenderBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/widgets.dart' as baseline show DecoratedBox;

/// Compares three ways to draw particles with the same motion, contours and colors.
class ParticleBenchmark extends StatefulWidget {
  /// Embeds a paused benchmark in a preview with bounded width and height.
  const ParticleBenchmark({super.key}) : _wrap = null;

  /// Gives an app page its renderer selector and scrolling benchmark body.
  /// The standalone example starts moving unless reduced motion is enabled.
  const ParticleBenchmark.page({super.key, required Widget Function(Widget modes, Widget body) this._wrap});
  final Widget Function(Widget modes, Widget body)? _wrap;

  @override
  State<ParticleBenchmark> createState() => _ParticleBenchmarkState();
}

typedef _FrameSample = ({double rate, double uiMs, double rasterMs});

enum _ParticleRenderer {
  div('Div', '逐 Div 绘制'),
  sizedBox('SizedBox', '逐 SizedBox + DecoratedBox 绘制'),
  canvas('Canvas', '逐 CustomPaint 绘制');

  const _ParticleRenderer(this.label, this.description);

  final String label;
  final String description;
}

class _ParticleBenchmarkState extends State<ParticleBenchmark> {
  static const _min = 100;
  static const _max = 1000;
  static const _ink = Color(0xff13283a);
  static const _muted = Color(0xff506879);
  static const _accent = Color(0xff087d72);
  static const _line = Color(0xffd6e5e9);
  static const Color _surface = .new(0xfff0f5f7);

  final _sample = ValueNotifier<_FrameSample?>(null);
  int _count = _min;
  bool _running = false;
  _ParticleRenderer _renderer = .div;
  bool _skipFrameBatch = false;
  bool? _reduceMotion;
  int? _sampleStart;
  int _frames = 0;
  int _buildUs = 0;
  int _rasterUs = 0;

  bool get _inline => widget._wrap == null;
  String _copy(String english, String chinese) => _inline ? english : chinese;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion == null) _setRunning(!_inline && !reduce);
    if (_reduceMotion == false && reduce) _setRunning(false);
    _reduceMotion = reduce;
  }

  @override
  void dispose() {
    if (_running) SchedulerBinding.instance.removeTimingsCallback(_record);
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

  /// 暂停时不订阅整帧计时，避免给同页的挂载测试增加采样开销。
  void _setRunning(bool running) {
    if (_running == running) return;
    _running = running;
    _resetWindow();
    final scheduler = SchedulerBinding.instance;
    if (running) {
      scheduler.addTimingsCallback(_record);
    } else {
      scheduler.removeTimingsCallback(_record);
    }
  }

  void _toggle() {
    setState(() => _setRunning(!_running));
    if (_running) _sample.value = null;
  }

  void _setCount(double value) {
    final next = value.round().clamp(_min, _max);
    if (next == _count) return;
    _resetWindow();
    _sample.value = null;
    setState(() => _count = next);
  }

  void _selectRenderer(_ParticleRenderer next) {
    if (_renderer == next) return;
    _resetWindow();
    _skipFrameBatch = true;
    _sample.value = null;
    setState(() => _renderer = next);
  }

  @override
  Widget build(BuildContext context) {
    final arena = _ParticleArena(count: _count, running: _running, renderer: _renderer);
    final modes = _rendererButtons();
    final wrap = widget._wrap;
    if (wrap == null) {
      return Div(
        style: const .new(bgColor: _surface, padding: .all(10), borderRadius: .all(.circular(16))),
        child: _content(Expanded(child: arena), modes: modes),
      );
    }
    return wrap(
      modes,
      Div(
        style: const .new(bgColor: _surface),
        child: LayoutBuilder(
          builder: (_, bounds) => Scroll(
            padding: const .all(14),
            children: [
              Center(
                child: SizedBox(
                  width: 1040,
                  child: _content(
                    SizedBox(height: (bounds.maxHeight - 206).clamp(170.0, 560.0), child: arena),
                    note: _label(
                      '${_renderer.description} · 三种模式共用运动轨迹、变形和渐变色。读数是整帧平均值；建议用 Profile 模式比较。',
                      size: 12,
                      color: _muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(Widget arena, {Widget? modes, Widget? note}) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      if (modes != null) Row(mainAxisAlignment: .end, children: [modes]),
      _controls(),
      arena,
      ?note,
    ],
  );

  Widget _rendererButtons() => SizedBox(
    width: 170,
    child: Div(
      style: const .new(bgColor: .new(0xffeaf2f4), padding: .all(3), borderRadius: .all(.circular(11))),
      child: Row(
        spacing: 2,
        children: [
          Expanded(flex: 3, child: _rendererButton(.div)),
          Expanded(flex: 5, child: _rendererButton(.sizedBox)),
          Expanded(flex: 4, child: _rendererButton(.canvas)),
        ],
      ),
    ),
  );

  Widget _rendererButton(_ParticleRenderer renderer) {
    final selected = renderer == _renderer;
    final color = selected ? const Color(0xffffffff) : _ink;
    return Button(
      key: .new('div-particle-mode-${renderer.name}'),
      semanticLabel: selected
          ? _copy('${renderer.label} (selected)', '${renderer.label}（当前模式）')
          : _copy('Switch to ${renderer.label}', '切换到 ${renderer.label}'),
      onTap: (_) => _selectRenderer(renderer),
      style: .new(
        height: 38,
        padding: const .symmetric(horizontal: 3),
        bgColor: selected ? _accent : null,
        borderRadius: .circular(8),
        cursor: SystemMouseCursors.click,
        onHover: const .new(opacity: .72),
        onFocusVisible: const .new(outline: .new(outlineColor: _accent, outlineWidth: 2)),
      ),
      child: FittedBox(
        fit: .scaleDown,
        child: _label(renderer.label, size: 11, color: color, weight: .w700),
      ),
    );
  }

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
            Expanded(
              child: _label(
                _copy('$_count particles', '$_count 个 ${_renderer == .canvas ? '粒子' : _renderer.label}'),
                size: 24,
                weight: .w800,
              ),
            ),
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
              child: _running ? _copy('Pause', '暂停运动') : _copy('Play', '继续运动'),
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
          valueLabelFormat: (value, _) => _copy('${value.round()} particles', '${value.round()} 个粒子'),
          style: .new(
            vars: {
              Tokens.slider: SliderThemeData(
                trackHeight: 6,
                builder: (_, state) => .new(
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
              ),
            },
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
              Expanded(
                child: _readout(_copy('Est. FPS', '估算 FPS'), sample == null ? '—' : sample.rate.toStringAsFixed(1)),
              ),
              Expanded(child: _readout('UI', sample == null ? '— ms' : '${sample.uiMs.toStringAsFixed(2)} ms')),
              Expanded(
                child: _readout(
                  _copy('Raster', '光栅'),
                  sample == null ? '— ms' : '${sample.rasterMs.toStringAsFixed(2)} ms',
                ),
              ),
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
  const _ParticleArena({required this.count, required this.running, required this.renderer});

  final int count;
  final bool running;
  final _ParticleRenderer renderer;

  @override
  State<_ParticleArena> createState() => _ParticleArenaState();
}

class _ParticleArenaState extends State<_ParticleArena> with SingleTickerProviderStateMixin {
  final _motion = _ParticleMotion();
  final _visuals = <Widget>[];
  late final Ticker _ticker;
  int _resumeBaseUs = 0;

  @override
  void initState() {
    super.initState();
    _motion.setCount(widget.count);
    _ticker = createTicker((elapsed) => _motion.advanceTo(_resumeBaseUs + elapsed.inMicroseconds));
    if (widget.running) _ticker.start();
  }

  @override
  void didUpdateWidget(_ParticleArena oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count != oldWidget.count) _motion.setCount(widget.count);
    if (widget.renderer != oldWidget.renderer) _visuals.clear();
    // 切模式只换画法。计时器和现有粒子的相位都不动。
    if (widget.running == oldWidget.running) return;
    if (widget.running) {
      _resumeBaseUs = _motion.elapsedUs;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Div(
    style: .new(bgColor: const .new(0xff142a3c), borderRadius: .circular(16), padding: const .all(7)),
    child: Div(
      style: const .new(
        gradient: RadialGradient(
          center: Alignment(-.4, -.6),
          radius: 1.2,
          colors: [.new(0xff182654), .new(0xff0d1231), .new(0xff050b1c)],
        ),
        clipBehavior: .hardEdge,
      ),
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox.expand(
            child: _ParticleField(key: const .new('div-particle-field'), motion: _motion, children: _buildVisuals()),
          ),
        ),
      ),
    ),
  );

  List<Widget> _buildVisuals() {
    final renderer = widget.renderer;
    if (_visuals.length > widget.count) _visuals.length = widget.count;
    while (_visuals.length < widget.count) {
      final i = _visuals.length;
      final seed = _motion.seedAt(i);
      final shape = _ParticleShape(_motion, i);
      // 三种画法只在这里分流。固定外接盒，让变形、旋转和缩放只发生在绘制阶段。
      _visuals.add(switch (renderer) {
        .div => Div(
          key: .new('div-particle-$i'),
          style: .new(
            width: seed.side,
            height: seed.side,
            gradient: shape.gradient,
            clipPath: ShapeBorderClipper(shape: shape),
          ),
        ),
        .sizedBox => SizedBox.square(
          key: .new('sized-particle-$i'),
          dimension: seed.side,
          child: baseline.DecoratedBox(
            decoration: ShapeDecoration(gradient: shape.gradient, shape: shape),
          ),
        ),
        .canvas => CustomPaint(
          key: .new('canvas-particle-$i'),
          size: .square(seed.side),
          painter: _ParticlePainter(shape),
        ),
      });
    }
    return _visuals.toList(growable: false);
  }
}

/// 一帧算一次中心坐标，各种画法用同一份粒子年龄驱动位移和外观。
class _ParticleMotion extends ChangeNotifier {
  final _random = math.Random(1703);
  final _seeds = <_ParticleSeed>[];
  final _birthUs = <int>[];
  // 两列交错存中心坐标 x、y。原地写入，不为每个粒子每帧创建位置对象。
  Float64List _centers = .new(0);
  Float64List _travel = .new(0);
  Size _bounds = .zero;
  int _elapsedUs = 0;

  int get elapsedUs => _elapsedUs;
  int ageUsAt(int i) => _elapsedUs - _birthUs[i];
  _ParticleSeed seedAt(int i) => _seeds[i];
  double centerXAt(int i) => _centers[2 * i];
  double centerYAt(int i) => _centers[2 * i + 1];

  /// 滑块只增删队尾；重新加入的粒子从其种子位置起跑。
  void setCount(int count) {
    final previous = _birthUs.length;
    if (count == previous) return;
    if (count < previous) {
      _birthUs.length = count;
      return;
    }
    while (_seeds.length < count) {
      // 后加入的粒子更细小，避免高密度时遮满场地。只按序号缩放，不打断已有粒子的轨迹。
      final scale = math.min(1.0, math.sqrt(_ParticleBenchmarkState._min / (_seeds.length + 1)));
      _seeds.add(_ParticleSeed(_random, scale));
    }
    while (_birthUs.length < count) {
      _birthUs.add(_elapsedUs);
    }
    if (_centers.length < count * 2) {
      final capacity = math.max(count * 2, _centers.length * 2);
      _centers = .new(capacity);
      _travel = .new(capacity);
      _updateTravel();
    } else {
      _updateTravel(from: previous);
    }
  }

  /// 尺寸未变时复用反弹边界；改尺寸只重算空间坐标，不重置时间。
  void setBounds(Size bounds) {
    if (_bounds == bounds) return;
    _bounds = bounds;
    _updateTravel();
  }

  void _updateTravel({int from = 0}) {
    for (var i = from; i < _birthUs.length; i++) {
      final side = _seeds[i].side;
      _travel[2 * i] = math.max(0.0, _bounds.width - side);
      _travel[2 * i + 1] = math.max(0.0, _bounds.height - side);
    }
    _sample(from);
  }

  /// 只通知场地重绘；时钟不触发 Widget 重建或布局。
  void advanceTo(int elapsedUs) {
    if (elapsedUs <= _elapsedUs) return;
    _elapsedUs = elapsedUs;
    _sample(0);
    notifyListeners();
  }

  void _sample(int from) {
    for (var i = from; i < _birthUs.length; i++) {
      final seed = _seeds[i];
      final t = (ageUsAt(i) % seed.periodUs) * 100 / seed.periodUs;
      final x = 2 * i;
      final radius = seed.side / 2;
      _centers[x] = radius + _travel[x] * _reflect(t + seed.xPhase, seed.xHalf);
      _centers[x + 1] = radius + _travel[x + 1] * _reflect(t + seed.yPhase, seed.yHalf);
    }
  }

  /// 三角波在 0、1 镜像折返，两个轴各自匀速反弹。
  static double _reflect(double phase, int half) => 1 - ((phase % (2 * half)) - half).abs() / half;
}

class _ParticleSeed {
  _ParticleSeed(math.Random random, double scale)
    : side = (15 + 13 * random.nextDouble()) * scale,
      hue = random.nextInt(360) / 360,
      periodUs = (7500 + random.nextInt(10000)) * Duration.microsecondsPerMillisecond,
      xHalf = random.nextBool() ? 25 : 50,
      yHalf = random.nextBool() ? 25 : 50,
      xPhase = random.nextInt(100),
      yPhase = random.nextInt(100);

  final double side, hue;
  final int periodUs, xHalf, yHalf, xPhase, yPhase;
}

/// 一个粒子的动态轮廓和流光。场地每帧统一重绘，不给粒子单独挂时钟或监听器。
class _ParticleShape extends ShapeBorder implements GradientTransform {
  _ParticleShape(this._motion, this._index);

  final _ParticleMotion _motion;
  final int _index;

  // 每个轮廓都从正上方顺时针取相同数量的点，插值时尖角不会交叉。
  static const _samples = 40;
  static final _outlines = [
    _radial(_samples), // 圆
    _polygon(_radial(10, .44)), // 五角星
    // 矩形从上边中点起步，保持相邻形态的顶点顺序。
    _polygon(const [
      .new(0, -.56),
      .new(.82, -.56),
      .new(.82, 0),
      .new(.82, .56),
      .new(0, .56),
      .new(-.82, .56),
      .new(-.82, 0),
      .new(-.82, -.56),
    ]),
    _polygon(_radial(8, .32)), // 四芒星
    _polygon(_radial(6)), // 六边形
    _polygon(_radial(3)), // 三角形
  ];

  static List<Offset> _radial(int count, [double innerRadius = 1]) => [
    for (var i = 0; i < count; i++) .fromDirection(2 * math.pi * i / count - math.pi / 2, i.isOdd ? innerRadius : 1),
  ];

  /// 沿边补点并保留所有顶点，即使采样数不能整除边数也不会削掉尖角。
  static List<Offset> _polygon(List<Offset> vertices) {
    final points = <Offset>[];
    for (var i = 0; i < vertices.length; i++) {
      final count = ((i + 1) * _samples / vertices.length).round() - points.length;
      final next = vertices[(i + 1) % vertices.length];
      for (var j = 0; j < count; j++) {
        points.add(Offset.lerp(vertices[i], next, j / count)!);
      }
    }
    return points;
  }

  /// 每隔 1～1.32 秒经过一个关键形状，按序号错开起点和速度。
  double get _phase {
    final stepUs = (1000 + _index % 5 * 80) * Duration.microsecondsPerMillisecond;
    return _index * 2.618 + _motion.ageUsAt(_index) / stepUs;
  }

  late final gradient = LinearGradient(
    begin: const Alignment(-3, -3),
    end: const Alignment(3, 3),
    tileMode: .repeated,
    transform: this,
    stops: const [0, 1 / 6, 2 / 6, .5, 4 / 6, 5 / 6, 1],
    colors: const [
      .new(0xff4effdb),
      .new(0xff50caff),
      .new(0xff9280ff),
      .new(0xffff79e6),
      .new(0xffff817b),
      .new(0xffffdd66),
      .new(0xff4effdb),
    ],
  );

  /// 平移一条首尾同色的光谱，避免换色时跳变。
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final shift = 3 * ((_motion.seedAt(_index).hue + _phase / 8) % 1);
    return .translationValues(-bounds.width * shift, -bounds.height * shift, 0);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final phase = _phase;
    final step = phase.floor();
    final from = _outlines[step % _outlines.length];
    final to = _outlines[(step + 1) % _outlines.length];
    final t = phase - step;
    final blend = t * t * (3 - 2 * t);
    // 在形态最清晰时舒展，过渡时收缩。所有顶点都在单位圆内，旋转不会穿墙。
    final radius = rect.shortestSide * (.5 - .56 * blend * (1 - blend));
    final angle = phase * (_index.isEven ? 1 : -1) * math.pi / 3;
    final cos = math.cos(angle) * radius;
    final sin = math.sin(angle) * radius;
    final center = rect.center;
    final path = Path();
    for (var i = 0; i < _samples; i++) {
      final x = from[i].dx + (to[i].dx - from[i].dx) * blend;
      final y = from[i].dy + (to[i].dy - from[i].dy) * blend;
      final dx = center.dx + cos * x - sin * y;
      final dy = center.dy + sin * x + cos * y;
      if (i == 0) {
        path.moveTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
      }
    }
    return path..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => .zero;

  @override
  ShapeBorder scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.shape);

  final _ParticleShape shape;
  final _brush = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawPath(shape.getOuterPath(rect), _brush..shader = shape.gradient.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => oldDelegate.shape != shape;
}

class _ParticleField extends MultiChildRenderObjectWidget {
  const _ParticleField({super.key, required this.motion, required super.children});

  final _ParticleMotion motion;

  @override
  _RenderParticleField createRenderObject(BuildContext context) => _RenderParticleField(motion);
}

class _ParticleParentData extends ContainerBoxParentData<RenderBox> {
  int index = 0;
  double halfWidth = 0;
  double halfHeight = 0;
}

/// 三种模式共用同一条子节点绘制路径：位置通过 paint offset 传递，不为每粒子包变换层。
class _RenderParticleField extends RenderBox with ContainerRenderObjectMixin<RenderBox, _ParticleParentData> {
  _RenderParticleField(this._motion);

  final _ParticleMotion _motion;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _motion.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParticleParentData) child.parentData = _ParticleParentData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    _motion.setBounds(size);
    final loose = constraints.loosen();
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(loose, parentUsesSize: true);
      (child.parentData! as _ParticleParentData)
        ..index = i++
        ..halfWidth = child.size.width / 2
        ..halfHeight = child.size.height / 2;
    }
  }

  /// 坐标转换用同一份实时位置，布局本身不保存运动中的偏移。
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as _ParticleParentData;
    transform.translateByDouble(
      _motion.centerXAt(data.index) - data.halfWidth,
      _motion.centerYAt(data.index) - data.halfHeight,
      0,
      1,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _ParticleParentData;
      // 中心来自运动，半尺寸来自外观；即使换尺寸，中心也不会偏移。
      context.paintChild(
        child,
        .new(
          offset.dx + _motion.centerXAt(data.index) - data.halfWidth,
          offset.dy + _motion.centerYAt(data.index) - data.halfHeight,
        ),
      );
    }
  }
}
