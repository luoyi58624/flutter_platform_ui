// Copyright (C) 2014, 2016, 2020, 2021 The Android Open Source Project
// SPDX-License-Identifier: Apache-2.0 (see LICENSE)
// Adapted from RippleAnimationSession, RippleDrawable and RippleShader.
// Flutter supplies the frame clock and canvas instead of Android's RenderThread.
part of 'index.dart';

/// Android 的 patterned ripple：短按也跑完入场，长按停在 0.5，松手才进入后半段。
final class _M3Wave extends _Wave with ChangeNotifier {
  _M3Wave(super.source, this.delta, this.opacity, super.color, super.waves, this.dpr) {
    _ticker.start();
    // fromAsset 已缓存程序。每个触点单独持有 shader，避免多个波纹互相覆盖参数。
    ui.FragmentProgram.fromAsset('packages/android_ui/src/commons/ripple/m3.frag').then((program) {
      if (_disposed) return;
      _shader = program.fragmentShader();
      notifyListeners();
    });
  }

  static const _enter = 450;
  static const _exit = 375;

  // Android PathInterpolator(.4, 0, .2, 1) 对 Path.approximate(.002) 的折线插值。
  // 以下是这条曲线的 24 个采样位置（以 1/32 为单位），不是等间距采样。
  static final _path = const [0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 16, 18, 20, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32]
      .map((step) {
        final t = step / 32;
        return Offset(t * (1.2 + t * (1.6 * t - 1.8)), t * t * (3 - 2 * t));
      })
      .toList(growable: false);

  final Offset delta;
  final double opacity;
  final double dpr;
  late final _ticker = Ticker(_tick);
  // 以本次应用的帧时钟为基准，避免长时间运行或测试中的纪元时间挤掉噪声的小数精度。
  late final _start = SchedulerBinding.instance.currentFrameTimeStamp.inMilliseconds;
  ui.FragmentShader? _shader;
  double _progress = 0;
  double _phase = 0;
  bool _released = false;
  bool _held = false;
  bool _disposed = false;

  void _tick(Duration elapsed) {
    final ms = elapsed.inMilliseconds + (_held ? _enter : 0);
    if (ms < _enter) {
      final x = ms / _enter;
      final i = _path.indexWhere((point) => point.dx >= x, 1);
      final a = _path[i - 1], b = _path[i];
      _progress = .5 * (a.dy + (b.dy - a.dy) * ((x - a.dx) / (b.dx - a.dx)));
      // 原生噪声时钟从按下时刻起，7000ms 内线性推进 7000 ~/ 214 个单位。
      _phase = _start + ms * (7000 ~/ 214) / 7000;
    } else if (!_released) {
      _progress = .5;
      _held = true;
      _ticker.stop();
    } else if (ms < _enter + _exit) {
      _progress = .5 + .5 * (ms - _enter) / _exit;
    } else {
      finish();
      return;
    }
    notifyListeners();
  }

  @override
  void release({bool cancel = false}) {
    // RippleDrawable 以 pressed 状态驱动，取消和抬手走同一条退出曲线。
    if (_released) return;
    _released = true;
    if (_held) _ticker.start();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget paint(double radius, Color tint, Size? bounds) =>
      CustomPaint(size: .square(radius * 2), painter: _M3Painter(this, tint, bounds));
}

/// 只重绘波纹。坐标换算到物理像素，避免高密度屏幕把 2.1px 的噪声网格放大。
final class _M3Painter extends CustomPainter {
  _M3Painter(this.wave, this.tint, this.bounds) : super(repaint: wave);

  final _M3Wave wave;
  final Color tint;
  final Size? bounds;

  @override
  void paint(Canvas canvas, Size size) {
    final shader = wave._shader;
    if (shader == null || wave._progress == 0 || size.isEmpty) return;
    final dpr = wave.dpr;
    final box = (bounds ?? size) * dpr;
    final width = box.width.roundToDouble();
    final height = box.height.roundToDouble();
    final radius = (size.shortestSide * dpr / 2).floorToDouble();
    if (width < 1 || height < 1 || radius < 1) return;
    final touch = wave.delta * dpr + Offset(width / 2, height / 2);
    shader
      ..setFloat(0, width)
      ..setFloat(1, height)
      ..setFloat(2, touch.dx)
      ..setFloat(3, touch.dy)
      ..setFloat(4, tint.r)
      ..setFloat(5, tint.g)
      ..setFloat(6, tint.b)
      ..setFloat(7, (tint.a * wave.opacity * 255).round() / 255)
      ..setFloat(8, radius * 2.3)
      ..setFloat(9, wave._progress);
    if (wave._progress < .5) _noise(shader, wave._phase);

    // Android 以热区中心和半对角线画圆。矩形的噪声坐标不能按外接正方形计算。
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(1 / dpr);
    canvas.translate(-width / 2, -height / 2);
    canvas.drawCircle(
      .new((width / 2).floorToDouble(), (height / 2).floorToDouble()),
      radius,
      Paint()..shader = shader,
    );
    canvas.restore();
  }

  /// 与 Android HWUI 的 AnimatedRippleDrawable 一样，每帧只计算一次三组位移与旋转。
  void _noise(ui.FragmentShader shader, double phase) {
    void grid(int i, double start, double speed, double direction, double angle) {
      shader
        ..setFloat(i, start + phase * speed * math.cos(direction))
        ..setFloat(i + 1, start + phase * speed * math.sin(direction))
        ..setFloat(i + 2, math.cos(angle))
        ..setFloat(i + 3, math.sin(angle));
    }

    final turn = phase * math.pi / 128;
    shader.setFloat(10, phase * .001);
    grid(11, .75, .01, .825, turn + 1.7 * math.pi);
    grid(15, .30, -.0066, .675, -turn + 2 * math.pi);
    grid(19, 1.5, -.0066, .525, turn + 2.75 * math.pi);
  }

  @override
  bool shouldRepaint(_M3Painter old) => wave != old.wave || tint != old.tint || bounds != old.bounds;
}
