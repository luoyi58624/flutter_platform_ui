import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../files/store.dart';
import 'preferences.dart';

/// 桌面、个性化预览与锁屏使用同一背景规则。
class const DesktopWallpaper({
  super.key,
  required final DesktopPreferences preferences,
  final Wallpaper? wallpaper,
  final BoxFit? fit,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = preferences;
    if (p.highContrast && wallpaper == null) return ColoredBox(color: p.surface, child: const SizedBox.expand());
    final picture = wallpaper ?? (p.showWallpaper ? p.wallpaper : Wallpaper.solid);
    final png = wallpaper == null ? p.desktopPng : p.lockPng;
    return ColoredBox(
      color: p.background,
      child: picture == .solid
          ? const SizedBox.expand()
          : picture == .custom && png != null
          ? Image.memory(png, fit: fit ?? p.fit, gaplessPlayback: true, excludeFromSemantics: true)
          : WallpaperPicture(picture, fit: fit ?? p.fit),
    );
  }
}

/// 示例照片的统一绘制入口，虚拟文件的目标不直接当作宿主路径或资源清单中的任意键。
class const WallpaperPicture(final Wallpaper? image, {super.key, final BoxFit fit = BoxFit.contain})
    extends StatelessWidget {
  factory WallpaperPicture.file(String? target, {BoxFit fit = BoxFit.contain}) =>
      WallpaperPicture(Wallpaper.fromFile(target), fit: fit);

  /// 对内置矢量样片使用画布尺寸。捕获文件直接读取 PNG 的 IHDR，无需解码整张照片。
  static Size dimensions(Entry entry) {
    final png = entry.png;
    if (png != null && png.length >= 24) {
      final bytes = ByteData.sublistView(png);
      final size = Size(bytes.getUint32(16).toDouble(), bytes.getUint32(20).toDouble());
      if (!size.isEmpty) return size;
    }
    return entry.target == 'assets/desktop.jpg' ? const Size(2560, 1600) : const Size(1600, 900);
  }

  /// 相机只生成与“隐私”设置预览一致的示例画面，不访问真实摄像头。
  static Future<Uint8List> cameraSample() async {
    final recorder = ui.PictureRecorder();
    const _Landscape(.ocean).paint(Canvas(recorder), const Size(1600, 900));
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(1600, 900);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw const FileProblem('无法保存照片。');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  /// 缩略图可按物理宽度解码，避免图标视图同时保留多张全尺寸截图。
  static Widget entry(Entry item, {BoxFit fit = BoxFit.contain, int? cacheWidth}) => item.png == null
      ? WallpaperPicture.file(item.target, fit: fit)
      : Image.memory(item.png!, fit: fit, cacheWidth: cacheWidth, excludeFromSemantics: true, gaplessPlayback: true);
  @override
  Widget build(BuildContext context) => switch (image) {
    .windows => Image.asset('assets/desktop.jpg', fit: fit, gaplessPlayback: true, excludeFromSemantics: true),
    .dusk || .ocean || .aurora || .fjord || .dunes || .glacier || .silk || .indigo => ClipRect(
      child: FittedBox(
        fit: fit,
        child: CustomPaint(size: const Size(1600, 900), painter: _Landscape(image!)),
      ),
    ),
    _ => const Center(child: WinIcon(.picture, size: 25)),
  };
}

/// 示例图在逻辑画布上绘制，不需要文件 I/O，也不为资源管理器的每个缩略图创建大位图。
class _Landscape extends CustomPainter {
  const _Landscape(this.image);
  final Wallpaper image;
  static const _area = Rect.fromLTWH(0, 0, 1600, 900);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1600, size.height / 900);
    canvas.clipRect(_area);
    switch (image) {
      case .dusk:
        _mountains(canvas);
      case .aurora || .fjord:
        _fjord(canvas, night: image == .aurora);
      case .dunes || .glacier:
        _relief(canvas, ice: image == .glacier);
      case .indigo || .silk:
        _petals(canvas, cool: image == .indigo);
      default:
        _waves(canvas);
    }
    canvas.restore();
  }

  void _fjord(Canvas canvas, {required bool night}) {
    final paint = Paint();
    final sky = night
        ? const [Color(0xff080c2c), Color(0xff133069), Color(0xff3f8da2), Color(0xff5ee2c6)]
        : const [Color(0xff077bb6), Color(0xff84d4f6), Color(0xfffdf5d6), Color(0xffff9c5d)];
    void fill(Rect rect, List<Color> colors) => canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
    fill(const Rect.fromLTWH(0, 0, 1600, 620), sky);
    fill(const Rect.fromLTWH(0, 620, 1600, 280), sky.reversed.toList());
    final rng = math.Random(75);
    if (night) {
      paint
        ..shader = null
        ..color = const Color(0xb4c7faff);
      for (int i = 0; i < 190; i++) {
        canvas.drawCircle(Offset(rng.nextDouble() * 1600, rng.nextDouble() * 440), rng.nextDouble() * 1.4, paint);
      }
      for (int i = 0; i < 3; i++) {
        final band = Path()..moveTo(-20, -160);
        for (double x = -20; x <= 1620; x += 8) {
          final y =
              300 +
              i * 25 -
              108 * math.cos(x / 230 + i * .74) -
              53 * math.sin(x / 97 - i * .9) -
              14 * math.cos(x / 48 + i);
          band.lineTo(x, y);
        }
        band
          ..lineTo(1620, -160)
          ..close();
        canvas.drawPath(
          band,
          paint
            ..shader = LinearGradient(
              begin: const Alignment(-.2, -1),
              end: Alignment.bottomCenter,
              colors: [const Color(0x0038ffdf), i == 1 ? const Color(0x819780ff) : const Color(0x862efdb4)],
            ).createShader(const Rect.fromLTWH(0, 35, 1600, 340)),
        );
      }
    } else {
      canvas.drawCircle(
        const Offset(965, 447),
        66,
        paint
          ..shader = null
          ..color = const Color(0xffffffe8),
      );
    }
    final tones = night
        ? const [0xff236182, 0xff173966, 0xff0b1a3a, 0xff040b22]
        : const [0xffb5acb2, 0xff6183a0, 0xff225777, 0xff0e3858];
    for (int i = 0; i < 4; i++) {
      final ridge = Path()..moveTo(0, 619);
      for (double x = 0; x <= 1600; x += 8) {
        final y =
            523 +
            i * 73 -
            265 * math.pow((x - 875).abs() / 875, 1.7) +
            57 * math.sin(x / (72 + i * 29) + i * 3) +
            math.sin(x / 29) * 13 +
            rng.nextDouble() * 14;
        ridge.lineTo(x, math.min(620, y));
      }
      ridge
        ..lineTo(1600, 620)
        ..close();
      final tone = Color(tones[i]);
      canvas.drawPath(
        ridge,
        paint
          ..shader = null
          ..color = tone,
      );
      canvas.save();
      canvas.translate(0, 620 + 620 * .65);
      canvas.scale(1, -.65);
      canvas.drawPath(ridge, paint..color = tone.withValues(alpha: .7));
      canvas.restore();
    }
    for (int i = 0; i < 270; i++) {
      final x = rng.nextDouble() * 1600, y = 620 + rng.nextDouble() * 280;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 10 + rng.nextDouble() * 110, y),
        paint
          ..color = const Color(0x39f7ffff)
          ..strokeWidth = 1 + rng.nextDouble() * 2,
      );
    }
    if (!night) {
      canvas.drawPath(
        Path()
          ..moveTo(915, 683)
          ..lineTo(973, 590)
          ..lineTo(973, 683)
          ..close()
          ..moveTo(981, 611)
          ..lineTo(1014, 682)
          ..lineTo(981, 682)
          ..close(),
        paint..color = const Color(0xfffffcf0),
      );
      canvas.drawPath(
        Path()
          ..moveTo(903, 688)
          ..lineTo(1027, 688)
          ..lineTo(1011, 701)
          ..lineTo(919, 701)
          ..close(),
        paint..color = const Color(0xff223452),
      );
    }
  }

  void _relief(Canvas canvas, {required bool ice}) {
    final swatches = ice
        ? const [0xff075796, 0xffd1f4ff, 0xffffffff, 0xff79dfea, 0xff2480be, 0xff074684, 0xff142758]
        : const [0xff963851, 0xffffd979, 0xffffdf8b, 0xffff9754, 0xffe04b30, 0xff992b37, 0xff391936];
    Color c(int index) => Color(swatches[index]);
    final paint = Paint();
    canvas.drawRect(
      _area,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, .18),
          colors: [c(0), c(1)],
        ).createShader(_area),
    );
    canvas.drawCircle(
      Offset(ice ? 1240 : 570, 343),
      91,
      paint
        ..shader = null
        ..color = const Color(0xfffffbea),
    );
    for (int i = 0; i < 6; i++) {
      final center = i.isEven ? 995.0 - i * 70 : 430.0 + i * 94;
      final top = 316 + i * 80.0;
      final bank = Path()
        ..moveTo(-10, top + 190)
        ..cubicTo(390, top + 256, center - 180, top - 5, center, top)
        ..cubicTo(center + 213, top + 4, 1340, top + 155, 1610, top + 115)
        ..lineTo(1610, 920)
        ..lineTo(-10, 920)
        ..close();
      final fraction = i / 5;
      final bright = Color.lerp(c(2), c(4), fraction)!;
      final shade = Color.lerp(c(4), c(6), fraction)!;
      canvas.drawPath(
        bank,
        paint
          ..shader = LinearGradient(
            begin: Alignment(i.isOdd ? -1 : 1, -.45),
            end: Alignment(i.isOdd ? 1 : -1, 1),
            colors: [bright, c(i < 3 ? 3 : 5), shade],
          ).createShader(bank.getBounds()),
      );
      final shadow = Path()
        ..moveTo(center, top)
        ..cubicTo(center + 213, top + 4, 1340, top + 155, 1610, top + 115)
        ..lineTo(1610, 920)
        ..lineTo(center + 120, 920)
        ..cubicTo(center - 200, top + 225, center + 150, top + 45, center, top)
        ..close();
      canvas.drawPath(
        shadow,
        paint
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomRight,
            colors: [shade, Color.lerp(shade, c(6), .8)!],
          ).createShader(shadow.getBounds()),
      );
    }
  }

  void _petals(Canvas canvas, {required bool cool}) {
    final colors = cool
        ? const [Color(0xff040221), Color(0xff4324ae), Color(0xff138ff0), Color(0xff8cf4ff)]
        : const [Color(0xff270732), Color(0xffab125c), Color(0xffff596b), Color(0xffffedbf)];
    final paint = Paint();
    canvas.drawRect(_area, paint..color = colors.first);
    canvas.translate(cool ? 1030 : 735, cool ? 430 : 515);
    if (!cool) canvas.scale(-1, 1);
    for (int i = 0; i < 24; i++) {
      final length = 1190 - 39 * i.toDouble();
      final petal = Path()
        ..moveTo(-45, 0)
        ..cubicTo(length * .62, -length * .60, length * .89, -length * .17, length, 0)
        ..cubicTo(length * .62, -length * .05, length * .29, length * .65, -45, 0)
        ..close();
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .24, .38, .6, .83, 1],
        colors: [colors[0], colors[1], colors[3], colors[2], colors[1], colors[0]],
      ).createShader(petal.getBounds());
      canvas.drawPath(petal, paint);
      canvas.rotate(cool ? .46 : .61);
    }
  }

  void _mountains(Canvas canvas) {
    final paint = Paint();
    void paintSky(Gradient gradient) => canvas.drawRect(_area, paint..shader = gradient.createShader(_area));
    paintSky(
      const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, .32, .55, .74, 1],
        colors: [Color(0xff181937), Color(0xff724e8a), Color(0xfff6967d), Color(0xffffd78e), Color(0xff664175)],
      ),
    );
    paintSky(
      const RadialGradient(
        center: Alignment(.38, .27),
        radius: .7,
        colors: [Color(0xffffefae), Color(0x9dffab76), Color(0x00ffa185)],
      ),
    );
    final stars = math.Random(32);
    paint
      ..shader = null
      ..color = const Color(0x9effffff);
    for (var i = 0; i < 90; i++) {
      canvas.drawCircle(
        Offset(stars.nextDouble() * 1600, stars.nextDouble() * 310),
        .4 + stars.nextDouble() * .9,
        paint,
      );
    }
    canvas.drawCircle(const Offset(1100, 524), 66, paint..color = const Color(0xffffebbb));
    for (var i = 0; i < 6; i++) {
      final rng = math.Random(i + 57);
      final ridge = Path()..moveTo(0, 900);
      for (var x = 0; x <= 1600; x += 8) {
        final peak = math.sin(x / 102 + i * 84) + .48 * math.cos(x / 28 - i * 34) + .35 * math.sin(x / 43);
        final dip = math.sin(x / 465 + i * .93) + .37 * math.cos(x / 271 - i);
        final y = 506 + 63 * i + peak * (12 + i * 3) - 64 * dip + rng.nextDouble() * 9;
        ridge.lineTo(x.toDouble(), y);
      }
      ridge
        ..lineTo(1600, 900)
        ..close();
      const tones = [0xffd67c83, 0xffb55d80, 0xff884875, 0xff563565, 0xff302352, 0xff161931];
      canvas.drawPath(ridge, paint..color = Color(tones[i]));
    }
  }

  void _waves(Canvas canvas) {
    final paint = Paint();
    canvas.drawRect(
      _area,
      paint
        ..shader = const RadialGradient(
          radius: 1.28,
          center: Alignment(.6, -.9),
          colors: [Color(0xff72f2df), Color(0xff13abc7), Color(0xff005197)],
        ).createShader(_area),
    );
    for (var i = 0; i < 7; i++) {
      final y = i * 93.0;
      final wave = Path()
        ..moveTo(-80, 110 + y)
        ..cubicTo(350, 760 + y * .72, 960, 40 - y * .2, 1690, 280 + y * 1.15)
        ..lineTo(1700, 1000)
        ..lineTo(-80, 1000)
        ..close();
      final tone = Color.lerp(const Color(0xff19dfcf), const Color(0xff001043), i / 6)!;
      final depth = Color.lerp(const Color(0xff117eae), const Color(0xff030f35), i / 6)!;
      canvas.drawPath(
        wave,
        paint
          ..style = PaintingStyle.fill
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [tone, depth, Color.lerp(tone, const Color(0xff007d90), .65)!],
          ).createShader(_area),
      );
      canvas.drawPath(
        wave,
        paint
          ..shader = null
          ..color = const Color(0x699efff7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      for (var j = 1; j < 12; j++) {
        final path = Path()
          ..moveTo(-80, 110 + y + j * 8)
          ..cubicTo(350, 760 + y * .72 + j * 12, 960, 40 - y * .2 - j * 4, 1690, 280 + y * 1.15 + j * 12);
        canvas.drawPath(
          path,
          paint
            ..color = const Color(0x267ffff6)
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => image != oldDelegate.image;
}
